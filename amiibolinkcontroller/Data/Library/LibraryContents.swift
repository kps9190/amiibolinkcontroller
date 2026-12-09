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
        let ids = Set(removed.map(\.id))
        tags.removeAll { ids.contains($0.id) }

        for tag in removed {
            editedTags?.removeValue(forKey: tag.id)
            let wasFavourite = favourites.remove(tag.id) != nil
            if let alternate = remaining.first(where: { $0.dataID == tag.dataID }) {
                if wasFavourite { favourites.insert(alternate.id) }
            } else {
                files.removeValue(forKey: tag.dataID)
            }
        }
    }
}
