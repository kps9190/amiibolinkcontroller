import Foundation

/// 화면과 SwiftData 저장 계층에서 공유하는 폴더 값이다. 기존 저장본을 읽을 수 있도록 새 필드의 디코딩을 고려한다.
struct AmiiboGame: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    var subtitle = ""
    var summary: String?
    var alternateTitle: String?

    var displayName: String {
        subtitle.isEmpty ? title : "\(title): \(subtitle)"
    }

    func matchesSearch(_ term: String) -> Bool {
        displayName.localizedStandardContains(term)
        || alternateTitle?.localizedStandardContains(term) == true
        || summary?.localizedStandardContains(term) == true
    }
}

/// id는 폴더 안에서 보이는 행, gameID는 현재 폴더, dataID는 공유 파일의 키다.
/// 직접 추가한 독립 항목은 sharedID가 없으므로 행 ID를 그대로 파일 키로 쓴다.
struct AmiiboTag: Identifiable, Codable, Equatable {
    let id: String
    let gameID: String
    let title: String
    var subtitle = ""
    var sharedID: String?
    var alternateTitle: String?

    var dataID: String { sharedID ?? id }

    func matchesSearch(_ term: String) -> Bool {
        title.localizedStandardContains(term)
        || alternateTitle?.localizedStandardContains(term) == true
        || subtitle.localizedStandardContains(term)
    }
}
