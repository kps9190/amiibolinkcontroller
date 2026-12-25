import Foundation
import Testing
@testable import amiibolinkcontroller

@MainActor
struct CatalogResetTests {
    @Test func clearsLocalEditsAndAcceptsSameCatalogueAgain() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.json")
        let library = try CatalogFixture.library(url: url)
        let original = try #require(library.tags.first)
        let second = try #require(library.tags.dropFirst().first)
        let binary = try #require(library.file(for: original))
        library.toggleFavourite(original)
        library.deleteTag(second)
        #expect(library.editTag(original, title: "Mine", subtitle: "Edited", data: Data([1]), photo: Data([2])))
        #expect(library.addGame(title: "My folder", subtitle: "", photo: Data([3])))
        let local = try #require(library.games.last)
        #expect(library.addTag(to: local, title: "Local", subtitle: "", data: Data([4])))
        let oldID = library.resetID

        try library.resetCatalog()
        #expect(library.resetID != oldID)
        #expect(library.catalogVersion == nil)
        #expect(library.games.isEmpty && library.tags.isEmpty)
        #expect(library.favouriteGames.isEmpty && library.favouriteTags.isEmpty)
        #expect(library.file(for: original) == nil)
        #expect(library.image(for: original) == nil)
        #expect(library.image(for: local) == nil)
        #expect(library.search("Mine", in: .library).isEmpty)
        #expect(try library.makeExport() == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
        #expect(AmiiboLibrary(url: url).games.isEmpty)

        try library.importCatalog(CatalogFixture.package.get())
        #expect(library.tags.first?.title == original.title)
        #expect(library.tags.contains { $0.id == second.id })
        #expect(library.game(id: local.id) == nil)
        #expect(library.file(for: original) == binary)
        #expect(library.favouriteTags.isEmpty)
    }

    @Test func resetWithoutLocalFileIsRepeatableAndClearsPersistentStore() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let db = folder.appending(path: "test.store")
        let reset = LibraryReset(url: folder.appending(path: "library.json"))
        do {
            let store = try AmiiboCatalogStore(url: db)
            try store.install(CatalogFixture.package.get())
            try reset.perform(in: store)
            #expect(try store.version == 0)
        }
        let reopened = try AmiiboCatalogStore(url: db)
        let loaded = try reopened.load(korean: true)
        #expect(try reopened.version == 0)
        #expect(loaded.games.isEmpty && loaded.tags.isEmpty && loaded.binaries.isEmpty)
        try reset.perform(in: reopened)
    }

    @Test func interruptedResetFollowsCommittedCatalogueVersion() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.json")
        let staged = url.appendingPathExtension("resetting")
        let reset = LibraryReset(url: url)
        let store = try AmiiboCatalogStore(inMemory: true)
        try store.install(CatalogFixture.package.get())
        let saved = LibraryContents(favourites: ["original"])
        try saved.save(to: staged)
        try reset.recoverIfNeeded(in: store)
        #expect(try LibraryContents.load(from: url).favourites == ["original"])

        try FileManager.default.moveItem(at: url, to: staged)
        try store.reset()
        try reset.recoverIfNeeded(in: store)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func unsafeLocalPathStopsBeforeCatalogueDeletion() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try AmiiboCatalogStore(inMemory: true)
        try store.install(CatalogFixture.package.get())
        #expect(throws: CocoaError.self) { try LibraryReset(url: folder).perform(in: store) }
        #expect(try store.version > 0)
        #expect(FileManager.default.fileExists(atPath: folder.path))
    }
}
