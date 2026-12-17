import Foundation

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

struct AmiiboTag: Identifiable, Codable {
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
