import Foundation

struct CatalogManifest: Decodable {
    struct Text: Decodable {
        let en: String
        let ko: String?
    }

    struct Game: Decodable {
        let id: String
        let title: Text
        let summary: Text?
    }

    struct Item: Decodable {
        let id: String
        let title: Text
        let dataId: String?
    }

    struct Entry: Decodable {
        let id: String
        let gameId: String
        let itemId: String
        let summary: Text?
    }

    let schemaVersion: Int
    let catalogVersion: Int
    let games: [Game]
    let items: [Item]
    let entries: [Entry]
}
