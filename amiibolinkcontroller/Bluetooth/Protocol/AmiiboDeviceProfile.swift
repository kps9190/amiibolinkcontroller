import Foundation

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
