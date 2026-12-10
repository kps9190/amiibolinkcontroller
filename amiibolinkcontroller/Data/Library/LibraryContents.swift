import Foundation

/// The local library file stores user changes separately from the catalog.
struct LibraryContents: Codable {
    struct EditedTag: Codable {
        let tag: AmiiboTag
        let game: AmiiboGame
    }

    var games: [AmiiboGame] = []
    var tags: [AmiiboTag] = []
    var favourites: Set<String> = []
    var files: [String: Data] = [:]
    var deletedGameIDs: Set<String>?
    var deletedTagIDs: Set<String>?
    var editedTags: [String: EditedTag]?

    mutating func removeTags(_ removed: [AmiiboTag], keeping remaining: [AmiiboTag]) {
        guard !removed.isEmpty else { return }
        let ids = Set(removed.map(\.id))
        tags.removeAll { ids.contains($0.id) }

        var firstRemainingIDByDataID: [String: String] = [:]
        for tag in remaining where firstRemainingIDByDataID[tag.dataID] == nil {
            firstRemainingIDByDataID[tag.dataID] = tag.id
        }

        for tag in removed {
            editedTags?.removeValue(forKey: tag.id)
            let wasFavourite = favourites.remove(tag.id) != nil
            if let alternateID = firstRemainingIDByDataID[tag.dataID] {
                if wasFavourite { favourites.insert(alternateID) }
            } else {
                files.removeValue(forKey: tag.dataID)
            }
        }
    }
}
