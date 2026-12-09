import CoreBluetooth
import Foundation
import Observation

@MainActor
@Observable
final class AmiLoopService: NSObject {
    enum State { case idle, scanning, connecting, ready, disconnecting }

    struct ConnectionIssue: Identifiable {
        let id = UUID()
        let message: String
        let recommendsDeviceReset: Bool

        init(error: Error) {
            message = error.localizedDescription
            switch error as? Failure {
            case .connectionTimedOut, .firmwareTimedOut, .timedOut:
                recommendsDeviceReset = true
            default:
                recommendsDeviceReset = (error as? CBError)?.code == .connectionTimeout
            }
        }
    }

    enum Failure: LocalizedError {
        case unavailable, unauthorized, poweredOff, timedOut, disconnected, invalidProfile, busy, frameTooLarge
        case modeRejected, scanTimedOut, connectionTimedOut, firmwareTimedOut

        var errorDescription: String? {
            switch self {
            case .unavailable: String(localized: "Bluetooth를 사용할 수 없습니다.")
            case .unauthorized: String(localized: "설정에서 앱의 Bluetooth 접근을 허용해 주세요.")
            case .poweredOff: String(localized: "Bluetooth를 켜 주세요.")
            case .scanTimedOut: String(localized: "주변에서 연결할 기기를 찾지 못했습니다.")
            case .connectionTimedOut: String(localized: "Bluetooth 연결을 준비하는 데 시간이 초과되었습니다.")
            case .firmwareTimedOut: String(localized: "Bluetooth에 연결했지만 펌웨어 버전을 불러오지 못 했습니다.")
            case .timedOut: String(localized: "기기 응답 시간이 초과되었습니다.")
            case .disconnected: String(localized: "기기 연결이 끊겼습니다.")
            case .invalidProfile: String(localized: "기기의 Bluetooth 서비스 또는 응답을 읽을 수 없습니다.")
            case .busy: String(localized: "다른 명령을 처리하고 있습니다.")
            case .frameTooLarge: String(localized: "이 Bluetooth 연결은 태그 패킷 크기를 지원하지 않습니다.")
            case .modeRejected: String(localized: "기기가 모드 변경을 확인하지 않았습니다.")
            }
        }
    }

    private struct Request {
        let continuation: CheckedContinuation<Data, Error>
        let expectsReply: Bool
        var written = false
        var reply: Data?
    }

    private struct Discovery {
        let peripheral: CBPeripheral
        let profile: AmiiboDeviceProfile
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
    @ObservationIgnored private var replyTimer: Task<Void, Never>?
    @ObservationIgnored private var recentlyDisconnected: (id: UUID, scanAfter: ContinuousClock.Instant)?
    @ObservationIgnored private var disconnectError: Error?
    private let history = DeviceHistory()

    // MARK: - Connection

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
        let peripheral = discovery.peripheral
        stopScan()
        device = peripheral
        profile = discovery.profile
        peripheral.delegate = self
        state = .connecting
        setupTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled { self?.end(Failure.connectionTimedOut) }
        }
        manager.connect(peripheral)
    }

    func disconnect() {
        if state == .scanning {
            finishConnection()
        } else if state == .connecting || state == .ready {
            end()
        }
    }

    // MARK: - Device commands

    func setMode(_ mode: AmiLoopMode) async throws {
        try await operate { profile in
            guard let deviceID = device?.identifier else { throw Failure.disconnected }
            let response = try await send(profile.modeCommand(mode))
            if profile == .amiLoop, response != AmiLoopProtocol.modeAcknowledgement {
                throw Failure.modeRejected
            }
            history[deviceID, profile] = mode
            if state == .ready, device?.identifier == deviceID { self.mode = mode }
        }
    }

    func upload(_ data: Data, name: String) async throws {
        try await transfer(data, tag: name)
    }

    func clearTag() async throws {
        try await transfer(AmiiboTagPayload.blankTag(), tag: String(localized: "빈 태그"))
    }

    func reset() async throws {
        try await operate { profile in
            guard let deviceID = device?.identifier else { throw Failure.disconnected }
            if profile == .amiLoop {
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

    private func transfer(_ data: Data, tag: String) async throws {
        try await operate { profile in
            guard let deviceID = device?.identifier else { throw Failure.disconnected }
            try await writeTag(data, name: tag, profile: profile, deviceID: deviceID)
        }
    }

    private func writeTag(_ data: Data, name: String, profile: AmiiboDeviceProfile, deviceID: UUID) async throws {
        let packets = profile.packets(for: data)
        progress = 0
        for (index, packet) in packets.enumerated() {
            _ = try await send(packet)
            progress = Double(index + 1) / Double(packets.count)
        }
        history.setLastWrittenName(name, for: deviceID, profile: profile)
        if state == .ready, device?.identifier == deviceID { lastWrittenName = name }
    }

    private func operate(_ action: (AmiiboDeviceProfile) async throws -> Void) async throws {
        guard state == .ready, let profile else { throw Failure.disconnected }
        guard !busy else { throw Failure.busy }
        busy = true
        defer { busy = false; progress = nil }
        try await action(profile)
    }

    // MARK: - Request and response

    private func send(_ frame: Data, expectsReply: Bool = true, timeoutError: Failure = .timedOut) async throws -> Data {
        try Task.checkCancellation()
        guard let device, let writer else { throw Failure.disconnected }
        guard pending == nil else { throw Failure.busy }
        guard frame.count <= device.maximumWriteValueLength(for: .withResponse) else {
            throw Failure.frameTooLarge
        }
        return try await withCheckedThrowingContinuation { continuation in
            pending = Request(continuation: continuation, expectsReply: expectsReply)
            replyTimer = Task { [weak self] in
                try? await Task.sleep(for: .seconds(8))
                if !Task.isCancelled { self?.end(timeoutError) }
            }
            device.writeValue(frame, for: writer, type: .withResponse)
        }
    }

    private func completeIfReady() {
        guard let pending, pending.written, !pending.expectsReply || pending.reply != nil else { return }
        complete(.success(pending.reply ?? Data()))
    }

    private func complete(_ result: Result<Data, Error>) {
        replyTimer?.cancel()
        replyTimer = nil
        let continuation = pending?.continuation
        pending = nil
        continuation?.resume(with: result)
    }

    // MARK: - Connection cleanup and discovery

    private func clearSession(_ error: Error?) {
        setupTimer?.cancel()
        setupTimer = nil
        complete(.failure(error ?? Failure.disconnected))
        writer = nil
        receiver = nil
        profile = nil
        firmware = nil
        mode = nil
        lastWrittenName = nil
    }

    private func end(_ error: Error? = nil) {
        guard let device, let manager else { return }
        state = .disconnecting
        disconnectError = error
        clearSession(error)
        manager.cancelPeripheralConnection(device)
    }

    private func finishConnection(_ error: Error? = nil) {
        stopScan()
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
            guard !Task.isCancelled, self?.state == .scanning, central.state == .poweredOn else { return }
            central.scanForPeripherals(withServices: nil)
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, let self, state == .scanning, devices.isEmpty else { return }
            finishConnection(Failure.scanTimedOut)
        }
    }

    private func stopScan() {
        scanTask?.cancel()
        scanTask = nil
        if manager?.isScanning == true { manager?.stopScan() }
    }
}

extension AmiLoopService: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            startScan(central)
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
        guard state == .scanning, discovered[peripheral.identifier] == nil,
              advertisementData[CBAdvertisementDataIsConnectable] as? Bool != false,
              let name, let profile = AmiiboDeviceProfile(advertisedName: name) else { return }
        discovered[peripheral.identifier] = Discovery(peripheral: peripheral, profile: profile)
        devices.append(peripheral.identifier)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard device === peripheral, state == .connecting else { return }
        peripheral.discoverServices([Self.serviceID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard device === peripheral else { return }
        finishConnection(state == .disconnecting ? nil : (error ?? Failure.disconnected))
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard device === peripheral else { return }
        if state == .ready, profile == .amiLoop {
            recentlyDisconnected = (peripheral.identifier, ContinuousClock.now.advanced(by: .seconds(1)))
        }
        finishConnection(state == .disconnecting ? nil : (error ?? Failure.disconnected))
    }
}

extension AmiLoopService: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard device === peripheral, state == .connecting else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.serviceID }) else {
            end(error ?? Failure.invalidProfile)
            return
        }
        peripheral.discoverCharacteristics([Self.writerID, Self.receiverID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard device === peripheral, state == .connecting else { return }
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
        peripheral.setNotifyValue(true, for: receiver)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard device === peripheral, state == .connecting, setupTimer != nil,
              receiver === characteristic else { return }
        guard error == nil, characteristic.isNotifying, let profile else {
            end(error ?? Failure.invalidProfile)
            return
        }
        if profile == .amiiboLink {
            finishSetup(firmware: nil)
            return
        }
        setupTimer?.cancel()
        setupTimer = nil
        let isReconnecting = recentlyDisconnected?.id == peripheral.identifier
        Task {
            do {
                if isReconnecting { try await Task.sleep(for: .milliseconds(350)) }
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
        self.firmware = firmware
        if let deviceID = device?.identifier, let profile {
            if recentlyDisconnected?.id == deviceID { recentlyDisconnected = nil }
            mode = history[deviceID, profile]
            lastWrittenName = history.lastWrittenName(for: deviceID, profile: profile)
        }
        state = .ready
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard device === peripheral, writer === characteristic, pending != nil else { return }
        if let error { end(error); return }
        pending?.written = true
        completeIfReady()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard device === peripheral, receiver === characteristic, pending?.expectsReply == true else { return }
        if let error { end(error); return }
        if pending?.reply == nil { pending?.reply = characteristic.value }
        completeIfReady()
    }
}
