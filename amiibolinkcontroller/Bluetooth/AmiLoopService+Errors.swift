import CoreBluetooth
import Foundation

extension AmiLoopService {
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
}
