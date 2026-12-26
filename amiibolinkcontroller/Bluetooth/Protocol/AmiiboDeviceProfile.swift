import Foundation

/// 두 기기는 같은 BLE 서비스 UUID를 사용하므로 광고 이름으로 명령 체계를 구분한다.
/// 연결 화면의 공통 흐름은 유지하고, 명령과 패킷 생성만 기기별 프로토콜에 맡긴다.
nonisolated enum AmiiboDeviceProfile: String, CaseIterable {
    case amiLoop = "AmiLoop"
    case amiiboLink = "AmiiboLink"

    static let service = "6E400001-B5A3-F393-E0A9-E50E24DCCA9E"
    static let write = "6E400002-B5A3-F393-E0A9-E50E24DCCA9E"
    static let receive = "6E400003-B5A3-F393-E0A9-E50E24DCCA9E"

    init?(advertisedName: String) {
        guard let profile = Self.allCases.first(where: { $0.rawValue.lowercased() == advertisedName.lowercased() }) else {
            return nil
        }
        self = profile
    }

    var reset: Data {
        switch self {
        case .amiLoop: AmiLoopProtocol.reset
        case .amiiboLink: AmiiboLinkProtocol.reset
        }
    }

    var resetExpectsReply: Bool { self == .amiiboLink }
    var requiresBlankTagBeforeReset: Bool { self == .amiLoop }

    /// 두 기기 모두 알림이 도착한 뒤 검사한다. AmiiboLink는 별도 응답 형식을 요구하지 않는다.
    func acceptsModeReply(_ reply: Data) -> Bool {
        switch self {
        case .amiLoop: reply == AmiLoopProtocol.modeAcknowledgement
        case .amiiboLink: true
        }
    }

    func acceptsWriteReply(_ reply: Data) -> Bool {
        switch self {
        case .amiLoop: AmiLoopProtocol.isValidWriteResponse(reply)
        case .amiiboLink: true
        }
    }

    func modeCommand(_ mode: AmiLoopMode) -> Data {
        switch self {
        case .amiLoop: AmiLoopProtocol.mode(mode)
        case .amiiboLink: AmiiboLinkProtocol.mode(mode)
        }
    }

    func modeTitle(_ mode: AmiLoopMode) -> String {
        switch (self, mode) {
        case (.amiiboLink, .manual): String(localized: "수동 랜덤")
        case (.amiiboLink, .automatic): String(localized: "자동 랜덤")
        default: mode.title
        }
    }

    func packets(for data: Data) -> [Data] {
        switch self {
        case .amiLoop: AmiLoopProtocol.packets(for: data)
        case .amiiboLink: AmiiboLinkProtocol.packets(for: data)
        }
    }
}
