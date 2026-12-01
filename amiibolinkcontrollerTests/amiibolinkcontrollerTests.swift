//
//  amiibolinkcontrollerTests.swift
//  amiibolinkcontrollerTests
//
//  Created by ming on 11/30/26.
//

import Foundation
import Testing
import ZIPFoundation
@testable import amiibolinkcontroller

private final class CatalogDownloadStub: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let file = try #require(Bundle.main.url(forResource: "catalog", withExtension: "zip"))
            let data = try Data(contentsOf: file)
            let status = url.path == "/updates/catalog.zip" ? 200 : 404
            let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1",
                                                       headerFields: ["Content-Length": String(data.count)]))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

struct amiibolinkcontrollerTests {
    @MainActor
    @Test func addingTagWithEmptyDataDoesNotCreateEntry() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)
        let game = try #require(library.games.first)
        let tagCount = library.tags.count

        #expect(!library.addTag(to: game, title: "Empty file", subtitle: "", data: Data()))
        #expect(library.tags.count == tagCount)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @MainActor
    @Test func exportCreatesJsonAndPreservesOriginalBinFiles() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)
        #expect(try library.makeExport() == nil)

        let game = try #require(library.games.first(where: { $0.id == "zelda-botw" }))
        let sharedTag = try #require(library.tags.first(where: { $0.id == "ocarina-link" }))
        let original = Data((0..<572).map { UInt8(truncatingIfNeeded: $0) })
        let source = directory.appending(path: "original.bin")
        try original.write(to: source)
        let imported = try AmiiboTagFile.readBinary(from: source)
        #expect(imported.data == original)
        #expect(library.attach(imported.data, to: sharedTag))
        #expect(library.addTag(to: game, title: "테스트 데이터", subtitle: "설명", data: imported.data))

        let snapshot = try #require(try AmiiboLibrary(url: url).makeExport())
        let destination = directory.appending(path: "Device Data", directoryHint: .isDirectory)
        try LibraryExportDocument(snapshot: snapshot).makeFolder().write(to: destination, options: .atomic, originalContentsURL: nil)
        let json = try Data(contentsOf: destination.appending(path: "data.json"))
        let manifest = try JSONDecoder().decode(LibraryExportSnapshot.Manifest.self, from: json)

        #expect(manifest.schemaVersion == 1)
        #expect(Set(manifest.games.map(\.id)) == ["zelda-botw", "zelda-totk", "android-game-5", "android-game-10"])
        #expect(manifest.entries.count == 5)
        let shared = manifest.entries.filter { $0.dataId == sharedTag.dataID }
        #expect(shared.count == 4)
        let path = try #require(shared.first?.binPath)
        #expect(shared.last?.binPath == path)
        #expect(try Data(contentsOf: destination.appending(path: path)) == original)
        let custom = try #require(manifest.entries.first(where: { $0.name == "테스트 데이터" }))
        #expect(custom.description == "설명")
        let customPath = try #require(custom.binPath)
        #expect(try Data(contentsOf: destination.appending(path: customPath)) == original)
    }

    @MainActor
    @Test func libraryRestoresCustomGamesTagsFilesAndFavourites() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)

        library.addGame(title: "Test game", subtitle: "Test folder")
        let game = try #require(library.games.first(where: { $0.title == "Test game" }))
        let data = Data([0x04, 0x12])
        let file = directory.appending(path: "amiibo.BIN")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: file)
        let attachment = try AmiiboTagFile.readBinary(from: file)
        #expect(attachment.name == "amiibo.BIN")
        #expect(library.addTag(to: game, title: "Test amiibo", subtitle: "Test note", data: attachment.data))
        let tag = try #require(library.tags.first(where: { $0.gameID == game.id }))
        library.toggleFavourite(tag)

        let reopened = AmiiboLibrary(url: url)
        #expect(reopened.favouriteTags.map(\.id) == [tag.id])
        #expect(reopened.file(for: tag) == data)
        reopened.toggleFavourite(tag)
        #expect(AmiiboLibrary(url: url).favouriteTags.isEmpty)
    }

    @MainActor
    @Test(arguments: [false, true])
    func gameDeletionPersistsAndRemovesItsTagsAndFiles(seedGame: Bool) throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)
        if !seedGame { library.addGame(title: "Custom game", subtitle: "") }
        let game = try #require(library.games.first { seedGame ? $0.id == "zelda-botw" : $0.title == "Custom game" })
        #expect(library.addTag(to: game, title: "Imported tag", subtitle: "", data: Data([0x04])))
        let tag = try #require(library.tags.first { $0.gameID == game.id && $0.title == "Imported tag" })
        library.toggleFavourite(tag)

        library.deleteGame(game)

        let reopened = AmiiboLibrary(url: url)
        #expect(!reopened.games.contains { $0.id == game.id })
        #expect(!reopened.tags.contains { $0.gameID == game.id })
        #expect(!reopened.isFavourite(tag))
        #expect(reopened.file(for: tag) == nil)
        #expect(reopened.games.contains { $0.id == "miitopia" })
    }

    @MainActor
    @Test func removingFavouriteKeepsTagAndDeletingOneEntryPreservesSharedData() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)
        let tag = try #require(library.tags.first { $0.id == "mipha" })
        let bytes = Data([0x04, 0x20])

        #expect(library.attach(bytes, to: tag))
        library.toggleFavourite(tag)
        library.removeFavourite(tag)
        #expect(library.favouriteTags.isEmpty)
        #expect(library.file(for: tag) == bytes)
        #expect(library.tags.contains { $0.id == tag.id })
        library.toggleFavourite(tag)
        library.deleteTag(tag)

        let reopened = AmiiboLibrary(url: url)
        #expect(reopened.favouriteTags.map(\.dataID) == [tag.dataID])
        #expect(reopened.file(for: tag) == bytes)
        #expect(!reopened.tags.contains { $0.id == tag.id })
        #expect(reopened.game(for: tag) != nil)
    }

    @MainActor
    @Test func oneAmiiboKeepsItsFavouriteAndFileAcrossGames() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)
        let original = try #require(library.tags.first { $0.id == "ocarina-link" })
        let tears = try #require(library.tags.first { $0.id == "totk-ocarina-link" })
        let game = try #require(library.game(for: tears))
        let bytes = Data([0x04, 0x20])

        #expect(library.attach(bytes, to: original))
        library.toggleFavourite(tears)
        #expect(library.isFavourite(original))
        #expect(library.favouriteTags.map(\.id) == [tears.id])
        #expect(library.file(for: tears) == bytes)

        library.deleteGame(game)
        let reopened = AmiiboLibrary(url: url)
        #expect(reopened.favouriteTags.map(\.id) == [original.id])
        #expect(reopened.file(for: original) == bytes)
    }

    @MainActor
    @Test func legacyGameFavouritesAreDiscardedAndAmiiboFavouritesAreKept() throws {
        struct SavedFavourites: Decodable {
            let favourites: Set<String>
        }

        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let legacy = Data(#"{"games":[],"tags":[],"favourites":["zelda-botw","mipha"],"files":{}}"#.utf8)
        try legacy.write(to: url)

        let library = AmiiboLibrary(url: url)
        #expect(library.favouriteTags.map(\.id) == ["mipha"])
        #expect(library.games.contains { $0.id == "zelda-botw" })
        let tag = try #require(library.favouriteTags.first)
        library.toggleFavourite(tag)
        let saved = try JSONDecoder().decode(SavedFavourites.self, from: Data(contentsOf: url))
        #expect(saved.favourites.isEmpty)
    }

    @MainActor
    @Test func catalogUpdatePersistsAndRejectsInvalidAndOlderVersions() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "catalog.store")
        let package = try AmiiboCatalogStore.bundledPackage()
        let seedData = package.manifest
        let seedVersion = try JSONDecoder().decode(CatalogManifest.self, from: seedData).catalogVersion
        do {
            let store = try AmiiboCatalogStore(url: url)
            try store.install(package)
            let english = try store.load(korean: false)
            let korean = try store.load(korean: true)
            #expect(english.games.count == 53)
            #expect(english.tags.count == 1562)
            #expect(english.binaries.count == 745)
            #expect(english.games.first?.title == "The Legend of Zelda: Breath of the Wild")
            #expect(korean.games.first?.title == "젤다의 전설 브레스 오브 더 와일드")
            let bowser = try #require(korean.tags.first { $0.title == "쿠파" })
            #expect(bowser.matchesSearch("Bowser"))
            #expect(bowser.matchesSearch("쿠파"))
            #expect(english.tags.first { $0.id == bowser.id }?.title == "Bowser")
            #expect(korean.tags.first { $0.id == "ocarina-link" }?.title == "링크 - 시간의 오카리나")

            var update = try #require(try JSONSerialization.jsonObject(with: seedData) as? [String: Any])
            var entries = try #require(update["entries"] as? [[String: Any]])
            entries[0]["summary"] = ["en": "Updated reward", "ko": "새 보상"]
            update["catalogVersion"] = seedVersion + 1
            update["entries"] = entries
            try store.install(JSONSerialization.data(withJSONObject: update))
            #expect(try store.version == seedVersion + 1)

            update["catalogVersion"] = seedVersion + 2
            entries[0]["itemId"] = "missing"
            update["entries"] = entries
            let malformed = try JSONSerialization.data(withJSONObject: update)
            #expect(throws: AmiiboCatalogStore.Failure.invalid) { try store.install(malformed) }
            #expect(throws: AmiiboCatalogStore.Failure.alreadyCurrent) { try store.install(seedData) }
        }
        let reopened = try AmiiboCatalogStore(url: url)
        #expect(try reopened.version == seedVersion + 1)
        #expect(try reopened.load(korean: true).tags.first?.subtitle == "새 보상")
    }

    @MainActor
    @Test func newLeafListsCompatibleCardsWithExistingBins() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = AmiiboLibrary(url: directory.appending(path: "library.json"), language: "ko")
        let newLeaf = library.tags.filter { $0.gameID == "animal-crossing-nl" }
        #expect(newLeaf.count == 472)
        #expect(newLeaf.allSatisfy { library.file(for: $0) != nil })
        let isabelle = try #require(newLeaf.first { $0.dataID == "0181000100440502" })
        #expect(isabelle.title == "여울")
        #expect(library.tags.contains { $0.gameID == "animal-crossing-nh" && $0.dataID == isabelle.dataID })
        #expect(!newLeaf.contains { $0.dataID == "0183020103a80502" })
    }

    @MainActor
    @Test func applyingZipPreservesLocalEditsAndFavourites() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = AmiiboLibrary(url: directory.appending(path: "library.json"), language: "en")
        let original = try #require(library.tags.first { $0.id == "skyward-link" })
        #expect(library.file(for: original)?.count == 540)
        library.toggleFavourite(original)
        let editedBinary = Data([0x04, 0x20])
        #expect(library.editTag(original, title: "My Link", subtitle: "My note", data: editedBinary))

        let seed = try AmiiboCatalogStore.bundledPackage()
        var manifest = try #require(JSONSerialization.jsonObject(with: seed.manifest) as? [String: Any])
        let updateVersion = try #require(library.catalogVersion) + 1
        manifest["catalogVersion"] = updateVersion
        var items = try #require(manifest["items"] as? [[String: Any]])
        let index = try #require(items.firstIndex { $0["id"] as? String == "01000000034e0902" })
        items[index]["title"] = ["en": "Updated Link"]
        manifest["items"] = items
        let manifestData = try JSONSerialization.data(withJSONObject: manifest)
        let archive = try Archive(accessMode: .create)
        try addFile(manifestData, path: "catalog.json", to: archive)
        let updated = try #require(seed.binaries["01000000034e0902"])
        try addFile(updated, path: "bins/01000000034e0902.bin", to: archive)
        let update = try #require(archive.data)
        try library.importCatalog(CatalogPackage(data: update))

        let edited = try #require(library.tags.first { $0.id == original.id })
        #expect(edited.title == "My Link")
        #expect(edited.subtitle == "My note")
        #expect(library.file(for: edited) == editedBinary)
        #expect(library.isFavourite(edited))
        #expect(library.tags.first { $0.id == "totk-skyward-link" }?.title == "Updated Link")
        #expect(library.catalogVersion == updateVersion)

        let wrongPath = try Archive(accessMode: .create)
        try addFile(manifestData, path: "catalog.json", to: wrongPath)
        try addFile(updated, path: "bins/01000000034b0902.bin", to: wrongPath)
        let mismatched = try #require(wrongPath.data)
        #expect(throws: CatalogPackage.Failure.invalidPackage) {
            try CatalogPackage(data: mismatched)
        }
    }

    @Test func acceptsServerBasesAndDirectHTTPSZipLinks() throws {
        #expect(try CatalogPackage.downloadURL(from: "example.com/updates").absoluteString
                == "https://example.com/updates/catalog.zip")
        #expect(try CatalogPackage.downloadURL(from: "https://example.com/releases/v3.zip").path == "/releases/v3.zip")
        #expect(throws: CatalogPackage.Failure.invalidAddress) {
            try CatalogPackage.downloadURL(from: "file:///private/catalog.zip")
        }
    }

    @Test func downloadingCatalogValidatesResponseAndLoadsZip() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CatalogDownloadStub.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let package = try await CatalogPackage.download(from: "example.com/updates", session: session)
        #expect(package.binaries.count == 745)
        await #expect(throws: CatalogPackage.Failure.downloadFailed) {
            try await CatalogPackage.download(from: "https://example.com/missing.zip", session: session)
        }
    }

    private func addFile(_ data: Data, path: String, to archive: Archive) throws {
        try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count)) { offset, length in
            let start = Int(offset)
            return data.subdata(in: start..<(start + length))
        }
    }

}
