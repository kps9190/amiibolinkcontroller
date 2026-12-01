import Foundation
import SwiftData

struct AmiiboCatalog {
    let games: [AmiiboGame]
    let tags: [AmiiboTag]
    var binaries: [String: Data] = [:]

    static let empty = Self(games: [], tags: [])
}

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

@Model
final class CatalogGameRecord {
    var identifier: String
    var position: Int
    var titleEN: String
    var titleKO: String?
    var summaryEN: String?
    var summaryKO: String?

    init(_ game: CatalogManifest.Game, position: Int) {
        identifier = game.id
        self.position = position
        titleEN = game.title.en
        titleKO = game.title.ko
        summaryEN = game.summary?.en
        summaryKO = game.summary?.ko
    }

    func value(korean: Bool) -> AmiiboGame {
        AmiiboGame(id: identifier, title: (korean ? titleKO : nil) ?? titleEN,
                   summary: (korean ? summaryKO : nil) ?? summaryEN,
                   alternateTitle: korean ? titleEN : titleKO)
    }
}

@Model
final class CatalogEntryRecord {
    var identifier: String
    var position: Int
    var gameID: String
    var dataID: String
    var titleEN: String
    var titleKO: String?
    var summaryEN: String?
    var summaryKO: String?

    init(_ entry: CatalogManifest.Entry, item: CatalogManifest.Item, position: Int) {
        identifier = entry.id
        self.position = position
        gameID = entry.gameId
        dataID = item.dataId ?? item.id
        titleEN = item.title.en
        titleKO = item.title.ko
        summaryEN = entry.summary?.en
        summaryKO = entry.summary?.ko
    }

    func value(korean: Bool) -> AmiiboTag {
        AmiiboTag(id: identifier, gameID: gameID, title: (korean ? titleKO : nil) ?? titleEN,
                  subtitle: (korean ? summaryKO : nil) ?? summaryEN ?? "", sharedID: dataID,
                  alternateTitle: korean ? titleEN : titleKO)
    }
}

@Model
final class CatalogBinaryRecord {
    var identifier: String
    var data: Data

    init(identifier: String, data: Data) {
        self.identifier = identifier
        self.data = data
    }
}

@Model
final class CatalogRelease {
    var version: Int

    init(version: Int) {
        self.version = version
    }
}

@MainActor
final class AmiiboCatalogStore {
    enum Failure: LocalizedError {
        case invalid
        case alreadyCurrent

        var errorDescription: String? {
            switch self {
            case .invalid: String(localized: "카탈로그 JSON 형식이 올바르지 않습니다.")
            case .alreadyCurrent: String(localized: "현재 카탈로그와 같거나 이전 버전입니다.")
            }
        }
    }

    private let container: ModelContainer
    private let context: ModelContext

    static func bundledPackage() throws -> CatalogPackage {
        guard let url = Bundle(for: CatalogGameRecord.self).url(forResource: "catalog", withExtension: "zip") else {
            throw Failure.invalid
        }
        return try CatalogPackage.readFile(url)
    }

    init(inMemory: Bool = false, url: URL? = nil) throws {
        let schema = Schema([CatalogGameRecord.self, CatalogEntryRecord.self, CatalogBinaryRecord.self, CatalogRelease.self])
        let configuration: ModelConfiguration
        if let url {
            configuration = ModelConfiguration("AmiiboCatalog", schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration("AmiiboCatalog", schema: schema, isStoredInMemoryOnly: inMemory,
                                               cloudKitDatabase: .none)
        }
        let container = try ModelContainer(for: schema, configurations: [configuration])
        self.container = container
        context = ModelContext(container)
        context.autosaveEnabled = false
    }

    var version: Int {
        get throws {
            try context.fetch(FetchDescriptor<CatalogRelease>()).first?.version ?? 0
        }
    }

    func install(_ package: CatalogPackage) throws {
        try install(package.manifest, binaries: package.binaries)
    }

    func install(_ data: Data, binaries: [String: Data] = [:]) throws {
        guard let manifest = try? JSONDecoder().decode(CatalogManifest.self, from: data),
              manifest.schemaVersion == 1, manifest.catalogVersion > 0, !manifest.games.isEmpty else {
            throw Failure.invalid
        }
        guard manifest.catalogVersion > (try version) else { throw Failure.alreadyCurrent }

        let games = Set(manifest.games.map(\.id))
        let entryIDs = Set(manifest.entries.map(\.id))
        let itemIDs = Set(manifest.items.map(\.id))
        let dataIDs = Set(manifest.items.map { $0.dataId ?? $0.id })
        guard games.count == manifest.games.count, !games.contains(""),
              entryIDs.count == manifest.entries.count, !entryIDs.contains(""),
              itemIDs.count == manifest.items.count, !itemIDs.contains(""),
              dataIDs.count == manifest.items.count, !dataIDs.contains(""),
              binaries.keys.allSatisfy(itemIDs.contains),
              manifest.entries.allSatisfy({ games.contains($0.gameId) && itemIDs.contains($0.itemId) }) else {
            throw Failure.invalid
        }
        let items = Dictionary(uniqueKeysWithValues: manifest.items.map { ($0.id, $0) })

        do {
            try context.fetch(FetchDescriptor<CatalogEntryRecord>()).forEach { context.delete($0) }
            try context.fetch(FetchDescriptor<CatalogGameRecord>()).forEach { context.delete($0) }
            try context.fetch(FetchDescriptor<CatalogBinaryRecord>()).forEach { context.delete($0) }
            try context.fetch(FetchDescriptor<CatalogRelease>()).forEach { context.delete($0) }
            for (position, game) in manifest.games.enumerated() {
                context.insert(CatalogGameRecord(game, position: position))
            }
            for (position, entry) in manifest.entries.enumerated() {
                guard let item = items[entry.itemId] else { throw Failure.invalid }
                context.insert(CatalogEntryRecord(entry, item: item, position: position))
            }
            for item in manifest.items {
                if let binary = binaries[item.id] {
                    context.insert(CatalogBinaryRecord(identifier: item.dataId ?? item.id, data: binary))
                }
            }
            context.insert(CatalogRelease(version: manifest.catalogVersion))
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func load(korean: Bool) throws -> AmiiboCatalog {
        let gameRows = try context.fetch(FetchDescriptor<CatalogGameRecord>(sortBy: [SortDescriptor(\.position)]))
        let tagRows = try context.fetch(FetchDescriptor<CatalogEntryRecord>(sortBy: [SortDescriptor(\.position)]))
        let files = try context.fetch(FetchDescriptor<CatalogBinaryRecord>())
        return AmiiboCatalog(games: gameRows.map { $0.value(korean: korean) },
                             tags: tagRows.map { $0.value(korean: korean) },
                             binaries: Dictionary(uniqueKeysWithValues: files.map { ($0.identifier, $0.data) }))
    }
}
