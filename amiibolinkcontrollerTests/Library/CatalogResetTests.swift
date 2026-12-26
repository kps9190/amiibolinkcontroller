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
        let reopened = AmiiboLibrary(url: url)
        #expect(reopened.errorMessage == nil)
        #expect(reopened.games.isEmpty && reopened.tags.isEmpty)
        #expect(reopened.catalogVersion == nil)
        let store = try AmiiboCatalogStore(url: url.appendingPathExtension("store"))
        #expect(try store.userLibrary.load() == LibraryContents())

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
        do {
            let store = try AmiiboCatalogStore(url: db)
            try store.install(CatalogFixture.package.get())
            try store.reset()
            #expect(try store.version == 0)
        }
        let reopened = try AmiiboCatalogStore(url: db)
        let loaded = try reopened.load(korean: true)
        #expect(try reopened.version == 0)
        #expect(loaded.games.isEmpty && loaded.tags.isEmpty && loaded.binaries.isEmpty)
        try reopened.reset()
    }

    @Test(arguments: [false, true])
    func interruptedLegacyResetFollowsCommittedCatalogueVersion(installed: Bool) throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.json")
        let staged = url.appendingPathExtension("resetting")
        let store = try AmiiboCatalogStore(inMemory: true)
        if installed { try store.install(CatalogFixture.package.get()) }
        let saved = LibraryContents(favourites: ["original"])
        try JSONEncoder().encode(saved).write(to: staged)
        let restored = try LegacyLibrary(url: url).migrate(into: store.userLibrary, catalogVersion: store.version)
        #expect(restored == (installed ? saved : LibraryContents()))
        #expect(!FileManager.default.fileExists(atPath: staged.path))
    }

    @Test func unsafeLocalPathStopsBeforeCatalogueDeletion() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.json")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let store = try AmiiboCatalogStore(url: url.appendingPathExtension("store"))
        try store.install(CatalogFixture.package.get())
        let library = AmiiboLibrary(url: url)
        #expect(library.errorMessage != nil)
        #expect(throws: CocoaError.self) { try library.resetCatalog() }
        #expect(try store.version > 0)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }
}
