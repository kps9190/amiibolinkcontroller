import Foundation
import SwiftData
import Testing
@testable import amiibolinkcontroller

@MainActor
struct UserLibraryMigrationTests {
    private let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private var json: URL { directory.appending(path: "amiibo-library.json") }
    private var db: URL { json.appendingPathExtension("store") }

    private func createLegacyStore() throws {
        // 실제 이전 버전과 같은 모델 다섯 개로 저장한 DB를 새 앱에서 그대로 연다.
        let schema = Schema([CatalogGameRecord.self, CatalogEntryRecord.self, CatalogBinaryRecord.self,
                             CatalogImageRecord.self, CatalogRelease.self])
        let config = ModelConfiguration("AmiiboCatalog", schema: schema, url: db, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)
        let game = CatalogManifest.Game(id: "base", title: .init(en: "Base", ko: "기본"), summary: nil)
        context.insert(CatalogGameRecord(game, position: 0))
        for (i, id) in ["edited", "hidden", "original"].enumerated() {
            let item = CatalogManifest.Item(id: id, title: .init(en: id, ko: nil), dataId: nil)
            let entry = CatalogManifest.Entry(id: id, gameId: game.id, itemId: id, summary: nil)
            context.insert(CatalogEntryRecord(entry, item: item, position: i))
            context.insert(CatalogBinaryRecord(identifier: id, data: Data([UInt8(i)])))
        }
        context.insert(CatalogImageRecord(identifier: "base", isGame: true, data: Data([42])))
        context.insert(CatalogRelease(version: 7))
        try context.save()
    }

    @Test func upgradesBothStoresAndPreservesSharedFilesAndEdits() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try createLegacyStore()
        let folder = AmiiboGame(id: "shared", title: "내 폴더", subtitle: "A",
                                summary: "설명", alternateTitle: "Personal")
        let local = AmiiboTag(id: "row", gameID: folder.id, title: "직접 추가", sharedID: "shared")
        let copy = AmiiboTag(id: "copy", gameID: "base", title: "같은 파일", sharedID: "shared")
        let edited = AmiiboTag(id: "edited", gameID: folder.id, title: "수정", subtitle: "이동",
                              sharedID: "edited", alternateTitle: "Edited")
        let photo = Data(repeating: 0x94, count: 1_200_000)
        let original = LibraryContents(games: [folder], tags: [local, copy], favourites: ["copy", "edited"],
                                       files: ["shared": Data([7]), "edited": Data([8])],
                                       gamePhotos: ["shared": Data([9])], tagPhotos: ["shared": photo],
                                       deletedGameIDs: ["removed"], deletedTagIDs: ["hidden"],
                                       editedTags: ["edited": .init(tag: edited, game: folder)])
        try JSONEncoder().encode(original).write(to: json)
        do {
            let library = AmiiboLibrary(url: json, language: "ko")
            #expect(library.errorMessage == nil)
            #expect(library.catalogVersion == 7)
            #expect(library.games.map(\.title) == ["기본", "내 폴더"])
            #expect(library.tags.map(\.id) == ["edited", "original", "row", "copy"])
            #expect(library.favouriteTags == [edited, copy])
            #expect(library.image(for: folder) == Data([9]))
            #expect(library.image(for: copy) == photo)
            #expect(library.file(for: edited) == Data([8]))
            #expect(!FileManager.default.fileExists(atPath: json.path))
        }
        let persisted = try AmiiboCatalogStore(url: db)
        #expect(try persisted.userLibrary.load() == original)
        let reopened = AmiiboLibrary(url: json, language: "en")
        let base = try #require(reopened.games.first)
        let tag = try #require(reopened.tags.first { $0.id == "original" })
        #expect(base.title == "Base")
        #expect(reopened.image(for: base) == Data([42]))
        #expect(reopened.file(for: tag) == Data([2]))
        #expect(reopened.file(for: copy) == reopened.file(for: local))
        #expect(reopened.isFavourite(local))
        reopened.toggleFavourite(local)
        #expect(AmiiboLibrary(url: json).favouriteTags == [edited])
        #expect(!FileManager.default.fileExists(atPath: json.path))
    }

    @Test func interruptedVerificationResumesWithoutDuplicates() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = LibraryContents(games: [AmiiboGame(id: "one", title: "One")])
        do {
            let store = try AmiiboCatalogStore(url: db)
            try JSONEncoder().encode(original).write(to: json)
            store.userLibrary.context.insert(UserLibraryMigration(verified: false))
            try store.userLibrary.save(from: LibraryContents(), to: original, change: .rows)
        }
        let resumed = AmiiboLibrary(url: json)
        #expect(resumed.errorMessage == nil)
        #expect(resumed.games == original.games)
        #expect(!FileManager.default.fileExists(atPath: json.path))
        try resumed.resetCatalog()
        try JSONEncoder().encode(original).write(to: json)
        let reopened = AmiiboLibrary(url: json)
        #expect(reopened.errorMessage == nil)
        #expect(reopened.games.isEmpty)
        #expect(FileManager.default.fileExists(atPath: json.path))
    }

    @Test func mismatchKeepsBothCopiesAndDoesNotEnableWrites() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = LibraryContents(files: ["bin": Data([1, 2, 3])])
        let different = LibraryContents(files: ["bin": Data([1, 2, 4])])
        let store = try AmiiboCatalogStore(url: db)
        let bytes = try JSONEncoder().encode(original)
        try bytes.write(to: json)
        store.userLibrary.context.insert(UserLibraryMigration(verified: false))
        try store.userLibrary.save(from: LibraryContents(), to: different, change: .rows)

        let library = AmiiboLibrary(url: json)
        #expect(library.errorMessage != nil)
        #expect(!library.addGame(title: "Blocked", subtitle: ""))
        #expect(try Data(contentsOf: json) == bytes)
        #expect(try store.userLibrary.load() == different)
    }

    @Test func invalidEditRollsBackAllPendingRowsAndMigrationState() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try AmiiboCatalogStore(url: db)
        let folder = AmiiboGame(id: "folder", title: "Before")
        let tag = AmiiboTag(id: "tag", gameID: folder.id, title: "Edited")
        let invalid = LibraryContents(games: [folder], editedTags: ["wrong": .init(tag: tag, game: folder)])
        let bytes = try JSONEncoder().encode(invalid)
        try bytes.write(to: json)
        #expect(throws: CocoaError.self) {
            try LegacyLibrary(url: json).migrate(into: store.userLibrary, catalogVersion: 0)
        }
        #expect(try store.userLibrary.load() == LibraryContents())
        #expect(try store.userLibrary.context.fetchCount(FetchDescriptor<UserLibraryMigration>()) == 0)
        #expect(try Data(contentsOf: json) == bytes)
    }

    @Test func failedMigrationPreservesSourceAndBlocksWritesUntilRetry() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try createLegacyStore()
        let damaged = Data("{".utf8)
        try damaged.write(to: json)
        let failed = AmiiboLibrary(url: json)
        #expect(failed.errorMessage != nil)
        #expect(!failed.addGame(title: "Blocked", subtitle: ""))
        #expect(throws: (any Error).self) { try failed.makeExport() }
        #expect(throws: (any Error).self) { try failed.resetCatalog() }
        #expect(try Data(contentsOf: json) == damaged)

        let repaired = LibraryContents(games: [AmiiboGame(id: "recovered", title: "Recovered")])
        try JSONEncoder().encode(repaired).write(to: json)
        let reopened = AmiiboLibrary(url: json)
        #expect(reopened.errorMessage == nil)
        #expect(reopened.catalogVersion == 7)
        #expect(reopened.games.map(\.id) == ["base", "recovered"])
    }
}
