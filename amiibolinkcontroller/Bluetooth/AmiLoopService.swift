import CoreBluetooth
import Foundation
import Observation

/// CoreBluetooth 콜백, 타이머, 화면에서 보는 연결 상태를 메인 액터에서 함께 관리한다.
/// BLE 연결 후 서비스·특성 탐색과 알림 구독을 마쳐야 쓰기 요청을 받을 수 있다.
@MainActor
@Observable
final class AmiLoopService: NSObject {
    enum State { case idle, scanning, connecting, retrying, ready, disconnecting }

    private struct Request {
        // GATT 쓰기 확인과 기기 알림은 순서가 바뀔 수 있어 각각 기록한다.
        let continuation: CheckedContinuation<Data, Error>
        let expectsReply: Bool
        var written = false
        var reply: Data?
    }

    private struct Discovery {
        let peripheral: CBPeripheral
        let profile: AmiiboDeviceProfile
    }

    private enum SetupStage: String {
        case link, services, characteristics, notifications, firmware
    }

    private enum Timing {
        static let scanTimeout: Duration = .seconds(15)
        static let connectionTimeout: Duration = .seconds(15)
        static let retryTimeout: Duration = .seconds(10)
        static let rediscoveryTimeout: Duration = .seconds(6)
        static let cancellationTimeout: Duration = .seconds(3)
        static let configurationTimeout: Duration = .seconds(15)
        static let replyTimeout: Duration = .seconds(8)
        static let reconnectScanDelay: Duration = .seconds(1)
        static let reconnectHandshakeDelay: Duration = .milliseconds(350)
    }

    private static let serviceID = CBUUID(string: AmiiboDeviceProfile.service)
    private static let writerID = CBUUID(string: AmiiboDeviceProfile.write)
    private static let receiverID = CBUUID(string: AmiiboDeviceProfile.receive)

    private(set) var state = State.idle
    private(set) var devices: [UUID] = []
    private(set) var profile: AmiiboDeviceProfile?
    private(set) var firmware: String?
    private(set) var mode: AmiLoopMode?
    private(set) var lastWrittenName: String?
    private(set) var busy = false
    private(set) var progress: Double?
    private(set) var connectionIssue: ConnectionIssue?

    var modeTitle: String? {
        guard let mode, let profile else { return nil }
        return profile.modeTitle(mode)
    }

    @ObservationIgnored private var manager: CBCentralManager?
    @ObservationIgnored private var discovered: [UUID: Discovery] = [:]
    @ObservationIgnored private var device: CBPeripheral?
    @ObservationIgnored private var writer: CBCharacteristic?
    @ObservationIgnored private var receiver: CBCharacteristic?
    @ObservationIgnored private var pending: Request?
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var setupTimer: Task<Void, Never>?
    @ObservationIgnored private var setupStage: SetupStage?
    @ObservationIgnored private var canRetryLink = false
    @ObservationIgnored private var retryTarget: UUID?
    @ObservationIgnored private var replyTimer: Task<Void, Never>?
    @ObservationIgnored private var recentlyDisconnected: (id: UUID, scanAfter: ContinuousClock.Instant)?
    @ObservationIgnored private var disconnectError: Error?
    private let history = DeviceHistory()

    // MARK: - 기기 검색과 연결

    /// 사용자가 기기 선택을 요청할 때 처음으로 중앙 관리자를 만든다. 권한 요청과 콜백은 메인 큐에서 처리한다.
    /// 이미 검색 또는 연결 중인 세션을 새 검색으로 덮어쓰지 않는다.
    func scan() {
        guard state == .idle else { return }
        connectionIssue = nil
        state = .scanning
        if let manager {
            centralManagerDidUpdateState(manager)
        } else {
            manager = CBCentralManager(delegate: self, queue: .main)
        }
    }

    func connect(_ id: UUID) {
        guard state == .scanning, let manager, let discovery = discovered[id] else { return }
        connect(discovery, using: manager, canRetry: true)
    }

    private func connect(_ discovery: Discovery, using manager: CBCentralManager, canRetry: Bool) {
        let id = discovery.peripheral.identifier
        // iOS 설정에 이미 연결된 기기도 앱에서 명시적으로 연결한 뒤 서비스와 특성을 구독해야 한다.
        let systemPeripheral = manager.retrieveConnectedPeripherals(withServices: [Self.serviceID])
            .first { $0.identifier == id }
        let peripheral = systemPeripheral ?? discovery.peripheral
        stopScan()
        retryTarget = nil
        canRetryLink = canRetry
        device = peripheral
        profile = discovery.profile
        peripheral.delegate = self
        state = .connecting
        advanceSetup(to: .link)
        startSetupTimer(for: canRetry ? Timing.connectionTimeout : Timing.retryTimeout,
                        failure: .connectionTimedOut)
        #if DEBUG
        if systemPeripheral != nil {
            print("[TagCabin Bluetooth] Opening an app connection to a system-connected device")
        }
        #endif
        manager.connect(peripheral)
    }

    func disconnect() {
        if state == .scanning {
            finishConnection()
        } else if state == .retrying {
            retryTarget = nil
            if device == nil { finishConnection() }
        } else if state == .connecting || state == .ready {
            end()
        }
    }

    // MARK: - 요청과 응답

    private func send(_ frame: Data, expectsReply: Bool = true, timeoutError: Failure = .timedOut) async throws -> Data {
        try Task.checkCancellation()
        guard let device, let writer else { throw Failure.disconnected }
        guard pending == nil else { throw Failure.busy }
        guard frame.count <= device.maximumWriteValueLength(for: .withResponse) else {
            throw Failure.frameTooLarge
        }
        return try await withCheckedThrowingContinuation { continuation in
            // 프로토콜 응답에 요청 ID가 없으므로 한 번에 프레임 하나만 보내고 응답을 기다린다.
            pending = Request(continuation: continuation, expectsReply: expectsReply)
            replyTimer = Task { [weak self] in
                try? await Task.sleep(for: Timing.replyTimeout)
                if !Task.isCancelled { self?.end(timeoutError) }
            }
            device.writeValue(frame, for: writer, type: .withResponse)
        }
    }

    /// 쓰기 확인과 기기 알림의 도착 순서는 보장되지 않는다. 응답이 필요한 명령은 두 콜백을 모두 기다린다.
    private func completeIfReady() {
        guard let pending, pending.written, !pending.expectsReply || pending.reply != nil else { return }
        complete(.success(pending.reply ?? Data()))
    }

    private func complete(_ result: Result<Data, Error>) {
        replyTimer?.cancel()
        replyTimer = nil
        let continuation = pending?.continuation
        // 쓰기 확인, 알림, 시간 초과 중 어느 경로에서 끝나더라도 대기를 한 번만 해제한다.
        pending = nil
        continuation?.resume(with: result)
    }

    // MARK: - 연결 종료와 재검색

    /// 처음 링크를 맺을 때와 서비스 탐색을 시작할 때 각각 설정한다. 서비스·특성·구독은 한 제한 시간을 공유한다.
    /// 펌웨어 조회부터는 개별 요청의 응답 타이머가 책임진다.
    private func startSetupTimer(for duration: Duration, failure: Failure) {
        setupTimer?.cancel()
        setupTimer = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled, let self, state == .connecting else { return }
            #if DEBUG
            print("[TagCabin Bluetooth] Timeout at \(setupStage?.rawValue ?? "unknown")")
            #endif
            if retryLink(waitingForCancellation: true) { return }
            end(failure)
        }
    }

    private func advanceSetup(to stage: SetupStage) {
        setupStage = stage
        #if DEBUG
        print("[TagCabin Bluetooth] Waiting for \(stage.rawValue)")
        #endif
    }

    private func rememberConnectedLoopForRetry() {
        // AmiLoop은 연결이 끊긴 직후 곧바로 다시 시도하면 준비되기 전일 수 있다.
        guard let device, profile == .amiLoop, setupStage != .link else { return }
        recentlyDisconnected = (device.identifier, ContinuousClock.now.advanced(by: Timing.reconnectScanDelay))
    }

    /// 특성과 대기 중인 명령을 정리한다. 재시도 경로는 사용자가 선택한 식별자와 탐색 결과가 아직 필요하다.
    /// 따라서 기기 목록을 비우고 idle로 전환하는 작업은 finishConnection에 둔다.
    private func clearSession(_ error: Error?) {
        setupTimer?.cancel()
        setupTimer = nil
        setupStage = nil
        complete(.failure(error ?? Failure.disconnected))
        writer = nil
        receiver = nil
        profile = nil
        firmware = nil
        mode = nil
        lastWrittenName = nil
    }

    /// 연결 취소 요청과 실제 해제 콜백 사이에는 새 연결을 시작하지 않는다.
    /// 해제 콜백이 오류 없이 도착해도 최초 실패 원인을 표시할 수 있도록 별도로 보관한다.
    private func end(_ error: Error? = nil) {
        guard let device, let manager else { return }
        rememberConnectedLoopForRetry()
        state = .disconnecting
        disconnectError = error
        clearSession(error)
        manager.cancelPeripheralConnection(device)
    }

    private func finishConnection(_ error: Error? = nil) {
        stopScan()
        retryTarget = nil
        canRetryLink = false
        let error = error ?? disconnectError
        disconnectError = nil
        clearSession(error)
        device?.delegate = nil
        device = nil
        discovered.removeAll()
        devices.removeAll()
        state = .idle
        if let error { connectionIssue = ConnectionIssue(error: error) }
    }

    private func startScan(_ central: CBCentralManager) {
        guard state == .scanning, scanTask == nil, !central.isScanning else { return }
        let scanAfter = recentlyDisconnected?.scanAfter
        scanTask = Task { [weak self] in
            if let scanAfter, scanAfter > ContinuousClock.now {
                try? await ContinuousClock().sleep(until: scanAfter)
            }
            guard !Task.isCancelled, let self, state == .scanning, central.state == .poweredOn else { return }
            for peripheral in central.retrieveConnectedPeripherals(withServices: [Self.serviceID]) {
                guard let name = peripheral.name,
                      let profile = AmiiboDeviceProfile(advertisedName: name) else { continue }
                registerDevice(peripheral, profile: profile)
            }
            central.scanForPeripherals(withServices: nil)
            try? await Task.sleep(for: Timing.scanTimeout)
            guard !Task.isCancelled, state == .scanning, devices.isEmpty else { return }
            finishConnection(Failure.scanTimedOut)
        }
    }

    private func registerDevice(_ peripheral: CBPeripheral, profile: AmiiboDeviceProfile) {
        let id = peripheral.identifier
        guard discovered[id] == nil else { return }
        discovered[id] = Discovery(peripheral: peripheral, profile: profile)
        devices.append(id)
    }

    private func retryLink(waitingForCancellation: Bool) -> Bool {
        // BLE 링크 연결에 실패한 경우에만 한 번 재시도한다. 서비스 탐색 이후의 실패는 오류로 표시한다.
        guard state == .connecting, setupStage == .link, canRetryLink,
              let device, let manager, manager.state == .poweredOn else { return false }
        canRetryLink = false
        retryTarget = device.identifier
        state = .retrying
        clearSession(nil)
        #if DEBUG
        print("[TagCabin Bluetooth] Scheduling one retry after rediscovery")
        #endif
        if waitingForCancellation {
            // 이전 연결 취소 콜백을 받은 뒤에 재검색한다. 취소 콜백이 오지 않는 경우에도 대기는 끝내야 한다.
            setupTimer = Task { [weak self] in
                try? await Task.sleep(for: Timing.cancellationTimeout)
                guard !Task.isCancelled, let self, state == .retrying else { return }
                #if DEBUG
                print("[TagCabin Bluetooth] First attempt did not finish cancelling")
                #endif
                finishConnection(retryTarget == nil ? nil : Failure.connectionTimedOut)
            }
            manager.cancelPeripheralConnection(device)
        } else {
            retryAfterDisconnect(manager)
        }
        return true
    }

    private func retryAfterDisconnect(_ central: CBCentralManager) {
        setupTimer?.cancel()
        setupTimer = nil
        device?.delegate = nil
        device = nil
        guard retryTarget != nil else {
            finishConnection()
            return
        }
        scanForRetry(central)
    }

    /// 재검색은 사용자가 선택했던 UUID에만 연결한다. 같은 모델이 여러 대 있어도 다른 기기에 쓰지 않는다.
    private func scanForRetry(_ central: CBCentralManager) {
        guard state == .retrying, device == nil, retryTarget != nil, scanTask == nil else { return }
        scanTask = Task { [weak self] in
            try? await Task.sleep(for: Timing.reconnectScanDelay)
            guard !Task.isCancelled, let self, state == .retrying, central.state == .poweredOn,
                  let retryTarget, let selected = discovered[retryTarget] else { return }
            if let peripheral = central.retrieveConnectedPeripherals(withServices: [Self.serviceID])
                .first(where: { $0.identifier == retryTarget }) {
                connect(Discovery(peripheral: peripheral, profile: selected.profile), using: central, canRetry: false)
                return
            }
            central.scanForPeripherals(withServices: nil)
            try? await Task.sleep(for: Timing.rediscoveryTimeout)
            guard !Task.isCancelled, state == .retrying else { return }
            #if DEBUG
            print("[TagCabin Bluetooth] Selected device did not reappear during the retry scan")
            #endif
            finishConnection(Failure.connectionTimedOut)
        }
    }

    private func stopScan() {
        scanTask?.cancel()
        scanTask = nil
        if manager?.isScanning == true { manager?.stopScan() }
    }
}

// MARK: - 기기 명령

extension AmiLoopService {
    func setMode(_ mode: AmiLoopMode) async throws {
        try await operate { profile, deviceID in
            let response = try await send(profile.modeCommand(mode))
            if profile == .amiLoop, response != AmiLoopProtocol.modeAcknowledgement {
                throw Failure.modeRejected
            }
            history[deviceID, profile] = mode
            if state == .ready, device?.identifier == deviceID { self.mode = mode }
        }
    }

    func upload(_ data: Data, name: String) async throws {
        try await operate { profile, deviceID in
            try await writeTag(data, name: name, profile: profile, deviceID: deviceID)
        }
    }

    /// AmiLoop의 빈 태그 쓰기와 초기화는 별도 명령이다. 두 번째 명령이 실패해도 첫 쓰기는 취소되지 않는다.
    /// 전체 절차가 끝난 뒤에만 기기별 모드와 전송 이름을 지운다.
    func reset() async throws {
        try await operate { profile, deviceID in
            if profile == .amiLoop {
                // 초기화 명령만 보내면 기기 버튼을 눌렀을 때 이전 태그가 복원될 수 있다.
                // 먼저 빈 태그를 정상 쓰기 절차로 전송한다.
                try await writeTag(AmiiboTagPayload.blankTag(), name: String(localized: "빈 태그"),
                                   profile: profile, deviceID: deviceID)
            }
            _ = try await send(profile.reset, expectsReply: profile.resetExpectsReply)
            history[deviceID, profile] = nil
            history.setLastWrittenName(nil, for: deviceID, profile: profile)
            if device?.identifier == deviceID {
                mode = nil
                lastWrittenName = nil
            }
        }
    }

    /// 진행률은 응답을 받은 패킷 수 기준이다. 이 함수의 성공은 BLE 전송 완료를 뜻하며 NFC 재판독을 수행하지 않는다.
    private func writeTag(_ data: Data, name: String, profile: AmiiboDeviceProfile, deviceID: UUID) async throws {
        let packets = profile.packets(for: data)
        progress = 0
        for (index, packet) in packets.enumerated() {
            let reply = try await send(packet)
            if profile == .amiLoop {
                guard AmiLoopProtocol.isValidWriteResponse(reply) else { throw Failure.invalidWriteResponse }
            }
            progress = Double(index + 1) / Double(packets.count)
        }
        // 화면의 전송 이름은 패킷 전체가 성공한 시점의 기록이다.
        history.setLastWrittenName(name, for: deviceID, profile: profile)
        if state == .ready, device?.identifier == deviceID { lastWrittenName = name }
    }

    /// 한 작업이 여러 프레임을 보낼 수 있다. 마지막 프레임이 끝날 때까지 다른 작업의 끼어들기를 막고,
    /// 비동기 대기 중 연결이 바뀌어도 기록은 작업 시작 시점의 기기에 귀속한다.
    private func operate(_ action: (AmiiboDeviceProfile, UUID) async throws -> Void) async throws {
        guard state == .ready, let profile, let deviceID = device?.identifier else {
            throw Failure.disconnected
        }
        guard !busy else { throw Failure.busy }
        busy = true
        defer {
            busy = false
            progress = nil
        }
        try await action(profile, deviceID)
    }
}

// MARK: - 중앙 관리자 콜백

extension AmiLoopService: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if state == .retrying { scanForRetry(central) }
            else { startScan(central) }
        case .unknown, .resetting:
            if device != nil { finishConnection(Failure.unavailable) }
            else { stopScan() }
        case .poweredOff:
            if state != .idle { finishConnection(Failure.poweredOff) }
        case .unauthorized:
            if state != .idle { finishConnection(Failure.unauthorized) }
        default:
            if state != .idle { finishConnection(Failure.unavailable) }
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        guard advertisementData[CBAdvertisementDataIsConnectable] as? Bool != false else { return }
        if state == .retrying, device == nil, central.isScanning, retryTarget == peripheral.identifier,
           let selected = discovered[peripheral.identifier] {
            connect(Discovery(peripheral: peripheral, profile: selected.profile), using: central, canRetry: false)
            return
        }
        guard state == .scanning, let name, let profile = AmiiboDeviceProfile(advertisedName: name) else { return }
        registerDevice(peripheral, profile: profile)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        // 취소하거나 재검색한 연결의 늦은 콜백이 현재 세션을 바꾸지 못하도록 한다.
        guard device === peripheral, state == .connecting, setupStage == .link else { return }
        advanceSetup(to: .services)
        startSetupTimer(for: Timing.configurationTimeout, failure: .configurationTimedOut)
        peripheral.discoverServices([Self.serviceID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard device === peripheral else { return }
        if state == .retrying {
            retryAfterDisconnect(central)
            return
        }
        if let code = (error as? CBError)?.code, code == .connectionTimeout || code == .connectionFailed,
           retryLink(waitingForCancellation: false) { return }
        finishConnection(state == .disconnecting ? nil : (error ?? Failure.disconnected))
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard device === peripheral else { return }
        if state == .retrying {
            retryAfterDisconnect(central)
            return
        }
        rememberConnectedLoopForRetry()
        finishConnection(state == .disconnecting ? nil : (error ?? Failure.disconnected))
    }
}

// MARK: - 주변 기기 콜백

extension AmiLoopService: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard device === peripheral, state == .connecting, setupStage == .services else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.serviceID }) else {
            end(error ?? Failure.invalidProfile)
            return
        }
        advanceSetup(to: .characteristics)
        peripheral.discoverCharacteristics([Self.writerID, Self.receiverID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard device === peripheral, state == .connecting, setupStage == .characteristics else { return }
        guard error == nil,
              let writer = service.characteristics?.first(where: { $0.uuid == Self.writerID }),
              writer.properties.contains(.write),
              let receiver = service.characteristics?.first(where: { $0.uuid == Self.receiverID }),
              !receiver.properties.intersection([.notify, .indicate]).isEmpty else {
            end(error ?? Failure.invalidProfile)
            return
        }
        self.writer = writer
        self.receiver = receiver
        advanceSetup(to: .notifications)
        peripheral.setNotifyValue(true, for: receiver)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard device === peripheral, state == .connecting, setupStage == .notifications,
              receiver === characteristic else { return }
        guard error == nil, characteristic.isNotifying, let profile else {
            end(error ?? Failure.invalidProfile)
            return
        }
        // AmiiboLink는 별도 펌웨어 조회 없이 준비 완료된다. AmiLoop은 알림을 받기 시작한 뒤 조회한다.
        if profile == .amiiboLink {
            finishSetup(firmware: nil)
            return
        }
        setupTimer?.cancel()
        setupTimer = nil
        advanceSetup(to: .firmware)
        let isReconnecting = recentlyDisconnected?.id == peripheral.identifier
        Task {
            do {
                if isReconnecting { try await Task.sleep(for: Timing.reconnectHandshakeDelay) }
                guard receiver === characteristic, state == .connecting else { return }
                let reply = try await send(AmiLoopProtocol.handshake, timeoutError: .firmwareTimedOut)
                guard receiver === characteristic, state == .connecting else { return }
                guard let version = AmiLoopProtocol.firmware(from: reply) else { throw Failure.invalidProfile }
                finishSetup(firmware: version)
            } catch {
                if receiver === characteristic, state == .connecting { end(error) }
            }
        }
    }

    private func finishSetup(firmware: String?) {
        setupTimer?.cancel()
        setupTimer = nil
        setupStage = nil
        self.firmware = firmware
        if let deviceID = device?.identifier, let profile {
            if recentlyDisconnected?.id == deviceID { recentlyDisconnected = nil }
            // 모드와 데이터 이름은 기기에서 읽어 온 값 대신 이 앱이 기기별로 기록한 값이다.
            mode = history[deviceID, profile]
            lastWrittenName = history.lastWrittenName(for: deviceID, profile: profile)
        }
        state = .ready
        #if DEBUG
        print("[TagCabin Bluetooth] Ready")
        #endif
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard device === peripheral, writer === characteristic, pending != nil else { return }
        if let error {
            end(error)
            return
        }
        pending?.written = true
        completeIfReady()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard device === peripheral, receiver === characteristic, pending?.expectsReply == true else { return }
        if let error {
            end(error)
            return
        }
        if pending?.reply == nil { pending?.reply = characteristic.value }
        completeIfReady()
    }
}
