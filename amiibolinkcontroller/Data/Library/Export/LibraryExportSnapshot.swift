import Foundation

nonisolated struct LibraryExportSnapshot: Sendable {
    struct Game: Codable {
        let id: String
        let name: String
        let description: String?
    }

    struct Entry: Codable {
        let id: String
        let gameId: String
        let dataId: String
        let name: String
        let description: String
        let binPath: String?
    }

    struct Manifest: Codable {
        let schemaVersion: Int
        let games: [Game]
        let entries: [Entry]
    }

    let manifest: Data
    let binaries: [String: Data]

    @MainActor
    init(games: [AmiiboGame], tags: [AmiiboTag], files: [String: Data]) throws {
        let gameIDs = Set(tags.map(\.gameID))
        let exportedGames = games.filter { gameIDs.contains($0.id) }.map {
            Game(id: $0.id, name: $0.displayName, description: $0.summary)
        }

        var paths: [String: String] = [:]
        var binaries: [String: Data] = [:]
        let entries = tags.map { tag in
            let dataID = tag.dataID
            if paths[dataID] == nil, let file = files[dataID] {
                let filename = "tag-\(binaries.count + 1).bin"
                binaries[filename] = file
                paths[dataID] = "bins/\(filename)"
            }
            return Entry(id: tag.id, gameId: tag.gameID, dataId: dataID,
                         name: tag.title, description: tag.subtitle, binPath: paths[dataID])
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        manifest = try encoder.encode(Manifest(schemaVersion: 1, games: exportedGames, entries: entries))
        self.binaries = binaries
    }
}
