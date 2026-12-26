import Foundation
import SwiftData
import Testing
import UIKit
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
            let data = try CatalogFixture.zip.get()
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

// 테스트 번들의 메타데이터로만 ZIP을 만든다. 각 BIN에는 검사에 필요한 ID만 채운다.
final class CatalogFixture: NSObject {
    static let zip = Result<Data, Error> {
        let url = try #require(Bundle(for: CatalogFixture.self).url(forResource: "catalog", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let manifest = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let items = try #require(manifest["items"] as? [[String: Any]])
        let archive = try Archive(accessMode: .create)
        try addFile(data, path: "catalog.json", to: archive)
        for item in items {
            let itemID = try #require(item["id"] as? String)
            var id = try #require(UInt64(itemID, radix: 16)).bigEndian
            var bytes = Data(repeating: 0, count: 540)
            withUnsafeBytes(of: &id) { bytes.replaceSubrange(0x54..<0x5c, with: $0) }
            try addFile(bytes, path: "bins/\(itemID).bin", to: archive)
        }
        return try #require(archive.data)
    }

    static let package = zip.flatMap { data in
        Result { try CatalogPackage(data: data) }
    }

    @MainActor
    static func library(url: URL, language: String = "en") throws -> AmiiboLibrary {
        let library = AmiiboLibrary(url: url, language: language)
        // 재실행 시 같은 SwiftData 저장소의 카탈로그도 함께 복원된다.
        if library.catalogVersion == nil { try library.importCatalog(package.get()) }
        return library
    }
}

struct CatalogTests {
    @Test func archiveCountsManifestAndAttachmentsAgainstOneLimit() throws {
        let archive = try Archive(accessMode: .create)
        let bytes = Data([1, 2, 3])
        try addFile(bytes, path: "bins/one.bin", to: archive)
        try addFile(bytes, path: "bins/two.bin", to: archive)
        let first = try #require(archive["bins/one.bin"])
        let second = try #require(archive["bins/two.bin"])

        // 2바이트 명세와 BIN 두 개가 정확히 맞는 경우와 1바이트 부족한 경우를 비교한다.
        var exact = try LibraryArchive(archive, limit: 8, manifestSize: 2)
        #expect(try exact.read(first, limit: 3) == bytes)
        #expect(try exact.read(second, limit: 3) == bytes)
        var short = try LibraryArchive(archive, limit: 7, manifestSize: 2)
        _ = try short.read(first, limit: 3)
        #expect(throws: CatalogPackage.Failure.tooLarge) {
            try short.read(second, limit: 3)
        }
    }

    @Test func archiveRejectsOversizedFilesAndInvalidImages() throws {
        let archive = try Archive(accessMode: .create)
        try addFile(Data([1, 2, 3]), path: "photos/item.png", to: archive)
        let entry = try #require(archive["photos/item.png"])
        var reader = try LibraryArchive(archive, limit: 10, manifestSize: 2)
        #expect(throws: CatalogPackage.Failure.invalidPackage) {
            try reader.read(entry, limit: 2)
        }
        #expect(throws: CatalogPackage.Failure.invalidPackage) {
            try reader.readImage(entry, limit: 3)
        }
    }

    @MainActor
    @Test func addingPhotoStorageKeepsAnExistingCatalog() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "catalog.store")
        let legacySchema = Schema([CatalogGameRecord.self, CatalogEntryRecord.self,
                                   CatalogBinaryRecord.self, CatalogRelease.self])
        do {
            let configuration = ModelConfiguration("AmiiboCatalog", schema: legacySchema, url: url,
                                                   cloudKitDatabase: .none)
            let legacy = try ModelContainer(for: legacySchema, configurations: [configuration])
            let context = ModelContext(legacy)
            context.insert(CatalogRelease(version: 5))
            try context.save()
        }

        let store = try AmiiboCatalogStore(url: url)
        #expect(try store.version == 5)
        #expect(try store.load(korean: false).gameImages.isEmpty)
    }

    @MainActor
    @Test func startsWithoutBundledCatalogAndAcceptsAnUpdate() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        for ext in ["zip", "bin"] {
            let files = Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
            #expect(files.isEmpty)
        }
        #expect(Bundle.main.url(forResource: "catalog", withExtension: "json") == nil)
        let library = AmiiboLibrary(url: directory.appending(path: "library.json"))

        #expect(library.errorMessage == nil)
        #expect(library.catalogVersion == nil)
        #expect(library.games.isEmpty)
        #expect(library.tags.isEmpty)
        #expect(library.favouriteTags.isEmpty)

        library.addGame(title: "My folder", subtitle: "")
        let localFolder = try #require(library.games.first)
        let manifest = """
        {
          "schemaVersion": 1,
          "catalogVersion": 1,
          "games": [{"id": "test-folder", "title": {"en": "Test folder"}}],
          "items": [{"id": "0000000000000001", "title": {"en": "Test data"}}],
          "entries": [{"id": "test-entry", "gameId": "test-folder", "itemId": "0000000000000001"}]
        }
        """
        let archive = try Archive(accessMode: .create)
        try addFile(Data(manifest.utf8), path: "catalog.json", to: archive)
        var binary = Data(repeating: 0, count: 540)
        binary[0x5b] = 1
        try addFile(binary, path: "bins/0000000000000001.bin", to: archive)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).pngData { renderer in
            renderer.cgContext.setFillColor(UIColor.red.cgColor)
            renderer.cgContext.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
        try addFile(image, path: "images/games/test-folder.png", to: archive)
        try addFile(image, path: "images/items/0000000000000001.png", to: archive)
        let zip = try #require(archive.data)
        let package = try CatalogPackage(data: zip)
        try library.importCatalog(package)

        #expect(library.catalogVersion == 1)
        let importedTag = try #require(library.tags.first)
        #expect(library.file(for: importedTag) == binary)
        #expect(library.image(for: importedTag) == image)
        let importedFolder = try #require(library.game(for: importedTag))
        #expect(library.image(for: importedFolder) == image)
        library.toggleFavourite(importedTag)
        let snapshot = try #require(try library.makeExport())
        let exported = try LibraryExportDocument(snapshot: snapshot).makeZIP()
        let restored = AmiiboLibrary(url: directory.appending(path: "restored.json"))
        try restored.importPackage(LibraryImport(data: exported))
        #expect(restored.games.map(\.id) == library.games.map(\.id))
        #expect(restored.favouriteTags.map(\.id) == [importedTag.id])
        #expect(restored.file(for: importedTag) == binary)
        #expect(restored.image(for: importedFolder) == image)
        #expect(restored.image(for: importedTag) == image)

        #expect(library.image(for: localFolder) == nil)
        #expect(library.games.contains { $0.id == localFolder.id })
        #expect(library.errorMessage == nil)
    }

    @MainActor
    @Test func catalogUpdatePersistsAndRejectsInvalidAndOlderVersions() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "catalog.store")
        let package = try CatalogFixture.package.get()
        let seedData = package.manifest
        let seed = try JSONDecoder().decode(CatalogManifest.self, from: seedData)
        let seedVersion = seed.catalogVersion
        let otherItems = seed.items.filter { !$0.id.hasSuffix("0502") }
        #expect(Set(otherItems.map(\.title.en)).count == otherItems.count)
        #expect(Set(otherItems.compactMap(\.title.ko)).count == otherItems.count)
        #expect(!seed.items.contains { $0.title.en.contains(" - Animal Crossing Card ") })
        #expect(!seed.items.contains { $0.title.ko?.contains(" - 동물의 숲 카드 ") == true })
        do {
            let store = try AmiiboCatalogStore(url: url)
            try store.install(package)
            let english = try store.load(korean: false)
            let korean = try store.load(korean: true)
            #expect(english.games.count == seed.games.count)
            #expect(english.tags.count == seed.entries.count)
            #expect(english.binaries.count == package.binaries.count)
            #expect(english.games.first?.title == "The Legend of Zelda: Breath of the Wild")
            #expect(korean.games.first?.title == "젤다의 전설 브레스 오브 더 와일드")
            let bowser = try #require(korean.tags.first { $0.title == "쿠파 - 슈퍼 스매시브라더스" })
            #expect(bowser.matchesSearch("Bowser"))
            #expect(bowser.matchesSearch("쿠파"))
            #expect(english.tags.first { $0.id == bowser.id }?.title == "Bowser - Super Smash Bros.")
            let chrom = korean.tags.filter { $0.gameID == "fire-emblem-engage" && $0.title.hasPrefix("크롬 - ") }
            #expect(Set(chrom.map(\.title)) == ["크롬 - 파이어 엠블렘", "크롬 - 슈퍼 스매시브라더스"])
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
        let library = try CatalogFixture.library(url: directory.appending(path: "library.json"), language: "ko")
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
        let library = try CatalogFixture.library(url: directory.appending(path: "library.json"), language: "en")
        let original = try #require(library.tags.first { $0.id == "skyward-link" })
        let destination = try #require(library.games.first { $0.id == "miitopia" })
        #expect(library.file(for: original)?.count == 540)
        library.toggleFavourite(original)
        let editedBinary = Data([0x04, 0x20])
        #expect(library.editTag(original, title: "My Link", subtitle: "My note", data: editedBinary,
                                destinationID: destination.id))

        let seed = try CatalogFixture.package.get()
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
        #expect(edited.gameID == destination.id)
        #expect(edited.title == "My Link")
        #expect(edited.subtitle == "My note")
        #expect(library.file(for: edited) == editedBinary)
        #expect(library.isFavourite(edited))
        #expect(library.tags.first { $0.id == "totk-skyward-link" }?.title == "Updated Link")
        #expect(library.tags.first { $0.id == "totk-skyward-link" }?.gameID == "zelda-totk")
        #expect(library.catalogVersion == updateVersion)

        let wrongPath = try Archive(accessMode: .create)
        try addFile(manifestData, path: "catalog.json", to: wrongPath)
        try addFile(updated, path: "bins/01000000034b0902.bin", to: wrongPath)
        let mismatched = try #require(wrongPath.data)
        #expect(throws: CatalogPackage.Failure.invalidPackage) {
            try CatalogPackage(data: mismatched)
        }
    }

    @MainActor
    @Test func exportedLibraryRoundTripsWithoutOverwritingLocalEdits() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = AmiiboLibrary(url: directory.appending(path: "source.json"))
        let image = UIGraphicsImageRenderer(size: CGSize(width: 3, height: 3)).jpegData(withCompressionQuality: 0.8) {
            $0.cgContext.setFillColor(UIColor.blue.cgColor)
            $0.cgContext.fill(CGRect(x: 0, y: 0, width: 3, height: 3))
        }
        source.addGame(title: "Folder", subtitle: "Folder note", photo: image)
        let folder = try #require(source.games.first)
        source.addGame(title: "Empty", subtitle: "")
        let binary = Data(repeating: 42, count: 540)
        source.addTag(to: folder, title: "One", subtitle: "Note", data: binary, photo: image)
        let snapshot = try #require(try source.makeExport())
        let data = try LibraryExportDocument(snapshot: snapshot).makeZIP()
        let archive = try Archive(data: data, accessMode: .read)
        #expect(archive["catalog.json"] != nil)
        #expect(archive["data.json"] == nil)
        let url = directory.appending(path: "backup.zip")
        try data.write(to: url)
        let package = try await LibraryImport.readFile(url)
        let destination = directory.appending(path: "destination.json")
        let library = AmiiboLibrary(url: destination)
        library.addGame(title: "Existing", subtitle: "")
        try library.importPackage(package)
        let tag = try #require(library.tags.first)
        #expect(tag.title == "One")
        #expect(tag.subtitle == "Note")
        #expect(library.game(for: tag)?.subtitle == "Folder note")
        #expect(library.file(for: tag) == binary)
        #expect(library.image(for: tag) == image)
        #expect(library.image(for: folder) == image)
        library.toggleFavourite(tag)
        #expect(library.editTag(tag, title: "Edited", subtitle: "Local", data: Data([7])))
        try library.importPackage(package)
        let reopened = AmiiboLibrary(url: destination)
        #expect(reopened.games.map(\.title) == ["Existing", "Folder", "Empty"])
        #expect(reopened.tags.map(\.title) == ["Edited"])
        #expect(reopened.favouriteTags.map(\.id) == [tag.id])
        #expect(reopened.file(for: tag) == Data([7]))
        #expect(reopened.catalogVersion == nil)
    }

    @MainActor
    @Test func exportRequiresItsReferencedBin() throws {
        let archive = try Archive(accessMode: .create)
        let manifest = """
        {"kind":"tagcabin-export","schemaVersion":1,"games":[{"id":"g","name":"Example"}],
         "entries":[{"id":"tag","gameId":"g","dataId":"tag","name":"Data 1",
                     "description":"","binPath":"bins/tag-1.bin"}]}
        """
        try addFile(Data(manifest.utf8), path: "catalog.json", to: archive)
        let incomplete = try #require(archive.data)
        #expect(throws: CatalogPackage.Failure.invalidPackage) { try LibraryImport(data: incomplete) }
        let binary = Data(repeating: 0, count: 540)
        try addFile(binary, path: "bins/tag-1.bin", to: archive)
        let data = try #require(archive.data)
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = AmiiboLibrary(url: directory.appending(path: "library.json"))
        try library.importPackage(LibraryImport(data: data))
        let tag = try #require(library.tags.first)
        #expect(library.game(for: tag)?.title == "Example")
        #expect(library.file(for: tag) == binary)
    }

    @Test func acceptsServerBasesAndDirectHTTPSZipLinks() throws {
        #expect(try CatalogPackage.downloadURL(from: "example.com/updates").absoluteString
                == "https://example.com/updates/catalog.zip")
        #expect(try CatalogPackage.downloadURL(from: "https://example.com/releases/v3.zip").path == "/releases/v3.zip")
        #expect(throws: CatalogPackage.Failure.invalidAddress) {
            try CatalogPackage.downloadURL(from: "file:///private/catalog.zip")
        }
    }

    @MainActor
    @Test func downloadingCatalogValidatesResponseAndLoadsZip() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CatalogDownloadStub.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let download = try await LibraryImport.download(from: "example.com/updates", session: session)
        guard case let .catalog(package) = download else {
            Issue.record("Expected a catalog update")
            return
        }
        let manifest = try JSONDecoder().decode(CatalogManifest.self, from: package.manifest)
        #expect(package.binaries.count == manifest.items.count)
        await #expect(throws: CatalogPackage.Failure.downloadFailed) {
            try await LibraryImport.download(from: "https://example.com/missing.zip", session: session)
        }
    }
}

private func addFile(_ data: Data, path: String, to archive: Archive) throws {
    try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count)) { offset, length in
        let start = Int(offset)
        return data.subdata(in: start..<(start + length))
    }
}
