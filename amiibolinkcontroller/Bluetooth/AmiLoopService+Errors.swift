import CoreBluetooth
import Foundation

extension AmiLoopService {
    /// 동일한 원인으로 연달아 실패해도 선택기가 새 알림을 열도록 사건마다 UUID를 만든다.
    /// 기기 재설정 안내는 연결·응답 시간 초과에 한정한다. 권한 거부나 검색 실패에는 표시하지 않는다.
    struct ConnectionIssue: Identifiable {
        let id = UUID()
        let message: String
        let recommendsDeviceReset: Bool

        init(error: Error) {
            message = error.localizedDescription
            switch error as? Failure {
            case .connectionTimedOut, .configurationTimedOut, .firmwareTimedOut, .timedOut:
                recommendsDeviceReset = true
            default:
                recommendsDeviceReset = (error as? CBError)?.code == .connectionTimeout
            }
        }
    }

    enum Failure: LocalizedError {
        case unavailable, unauthorized, poweredOff, timedOut, disconnected, invalidProfile, busy, frameTooLarge
        case modeRejected, invalidWriteResponse, scanTimedOut, connectionTimedOut, configurationTimedOut, firmwareTimedOut

        var errorDescription: String? {
            switch self {
            case .unavailable: String(localized: "Bluetooth를 사용할 수 없습니다.")
            case .unauthorized: String(localized: "설정에서 앱의 Bluetooth 접근을 허용해 주세요.")
            case .poweredOff: String(localized: "Bluetooth를 켜 주세요.")
            case .scanTimedOut: String(localized: "주변에서 연결할 기기를 찾지 못했습니다.")
            case .connectionTimedOut: String(localized: "Bluetooth 연결을 준비하는 데 시간이 초과되었습니다.")
            case .configurationTimedOut: String(localized: "Bluetooth에 연결했지만 기기 통신 준비 시간이 초과되었습니다.")
            case .firmwareTimedOut: String(localized: "Bluetooth에 연결했지만 펌웨어 버전을 불러오지 못 했습니다.")
            case .timedOut: String(localized: "기기 응답 시간이 초과되었습니다.")
            case .disconnected: String(localized: "기기 연결이 끊겼습니다.")
            case .invalidProfile: String(localized: "기기의 Bluetooth 서비스 또는 응답을 읽을 수 없습니다.")
            case .busy: String(localized: "다른 명령을 처리하고 있습니다.")
            case .frameTooLarge: String(localized: "이 Bluetooth 연결은 태그 패킷 크기를 지원하지 않습니다.")
            case .modeRejected: String(localized: "기기가 모드 변경을 확인하지 않았습니다.")
            case .invalidWriteResponse: String(localized: "기기의 쓰기 응답이 올바르지 않습니다. 데이터를 다시 전송해 주세요.")
            }
        }
    }
}
