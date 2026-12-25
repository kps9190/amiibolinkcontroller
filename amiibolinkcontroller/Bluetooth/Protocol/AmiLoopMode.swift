import Foundation

/// rawValue는 전송 명령과 기기별 저장 이력에 쓰인다. 사례의 순서가 바뀌어도 번호는 유지한다.
nonisolated enum AmiLoopMode: UInt8, CaseIterable, Identifiable {
    case manual = 0, sequential = 1, automatic = 2

    var id: Self { self }

    var title: String {
        switch self {
        case .manual: String(localized: "수동")
        case .sequential: String(localized: "순차")
        case .automatic: String(localized: "자동")
        }
    }
}
