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

    init(games: [Game], entries: [Entry], binaries: [String: Data]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        manifest = try encoder.encode(Manifest(schemaVersion: 1, games: games, entries: entries))
        self.binaries = binaries
    }
}
