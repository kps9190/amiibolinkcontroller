import Foundation
import Testing
import ZIPFoundation
@testable import amiibolinkcontroller

struct AmiiboLibraryTests {
    @MainActor
    @Test func addingTagWithEmptyDataDoesNotCreateEntry() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = try CatalogFixture.library(url: url)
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
        let library = try CatalogFixture.library(url: url)
        #expect(try AmiiboLibrary(url: url).makeExport() == nil)
        #expect(try library.makeExport() != nil)

        let game = try #require(library.games.first(where: { $0.id == "zelda-botw" }))
        let sharedTag = try #require(library.tags.first(where: { $0.id == "ocarina-link" }))
        let original = Data((0..<572).map { UInt8(truncatingIfNeeded: $0) })
        let source = directory.appending(path: "original.bin")
        try original.write(to: source)
        let imported = try AmiiboTagFile.readBinary(from: source)
        #expect(imported.data == original)
        #expect(library.attach(imported.data, to: sharedTag))
        #expect(library.addTag(to: game, title: "테스트 데이터", subtitle: "설명", data: imported.data))

        let snapshot = try #require(try CatalogFixture.library(url: url).makeExport())
        let zip = try LibraryExportDocument(snapshot: snapshot).makeZIP()
        let archive = try Archive(data: zip, accessMode: .read)
        func read(_ path: String) throws -> Data {
            let entry = try #require(archive[path])
            var bytes = Data()
            _ = try archive.extract(entry) { bytes.append($0) }
            return bytes
        }
        let json = try read("catalog.json")
        let manifest = try JSONDecoder().decode(LibraryExportSnapshot.Manifest.self, from: json)

        #expect(manifest.schemaVersion == 1)
        #expect(manifest.games.map(\.id) == library.games.map(\.id))
        #expect(manifest.entries.map(\.id) == library.tags.map(\.id))
        let shared = manifest.entries.filter { $0.dataId == sharedTag.dataID }
        #expect(shared.count == 4)
        let path = try #require(shared.first?.binPath)
        #expect(shared.last?.binPath == path)
        #expect(try read(path) == original)
        let custom = try #require(manifest.entries.first(where: { $0.name == "테스트 데이터" }))
        #expect(custom.description == "설명")
        let customPath = try #require(custom.binPath)
        #expect(try read(customPath) == original)

        // 같은 카탈로그를 나중에 설치해도 공유 데이터와 폴더는 한 번씩만 표시한다.
        let restored = AmiiboLibrary(url: directory.appending(path: "restored.json"))
        let backup = try LibraryImport(data: zip)
        try restored.importPackage(backup)
        #expect(restored.tags.count == library.tags.count)
        #expect(restored.tags.allSatisfy { restored.file(for: $0) == library.file(for: $0) })
        let catalog = try CatalogFixture.package.get()
        try restored.importCatalog(catalog)
        let version = restored.catalogVersion
        try restored.importPackage(backup)
        #expect(restored.catalogVersion == version)
        #expect(Set(restored.games.map(\.id)).count == restored.games.count)
        #expect(Set(restored.tags.map(\.id)).count == restored.tags.count)
        #expect(restored.tags.count { $0.dataID == sharedTag.dataID } == 4)
        #expect(restored.file(for: sharedTag) == original)
    }

    @MainActor
    @Test func completeExportUsesVisibleRowsAndCurrentAttachments() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = try CatalogFixture.library(url: directory.appending(path: "source.json"))
        let tag = try #require(library.tags.first { $0.id == "ocarina-link" })
        let removed = try #require(library.tags.first { $0.id == "totk-ocarina-link" })
        let original = try #require(library.game(for: tag))
        library.addGame(title: "Moved", subtitle: "")
        let folder = try #require(library.games.last)
        let replacement = Data(repeating: 13, count: 540)
        #expect(library.editTag(tag, title: "Edited", subtitle: "Updated", data: replacement,
                                destinationID: folder.id))
        library.toggleFavourite(tag)
        library.deleteTag(removed)
        library.deleteGame(original)

        let snapshot = try #require(try library.makeExport())
        let zip = try LibraryExportDocument(snapshot: snapshot).makeZIP()
        let destination = AmiiboLibrary(url: directory.appending(path: "destination.json"))
        try destination.importPackage(LibraryImport(data: zip))
        #expect(destination.games.map(\.id) == library.games.map(\.id))
        #expect(destination.tags.map(\.id) == library.tags.map(\.id))
        #expect(!destination.tags.contains { $0.id == removed.id })
        #expect(!destination.games.contains { $0.id == original.id })
        let saved = try #require(destination.favouriteTags.first)
        #expect(saved.gameID == folder.id)
        #expect(saved.title == "Edited")
        #expect(saved.subtitle == "Updated")
        #expect(destination.file(for: saved) == replacement)
    }

    @MainActor
    @Test func libraryRestoresCustomGamesTagsFilesAndFavourites() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = AmiiboLibrary(url: url)

        library.addGame(title: "Test game", subtitle: "Test folder", photo: Data([1, 2, 3]))
        let game = try #require(library.games.first(where: { $0.title == "Test game" }))
        let data = Data([0x04, 0x12])
        let file = directory.appending(path: "amiibo.BIN")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: file)
        let attachment = try AmiiboTagFile.readBinary(from: file)
        #expect(attachment.name == "amiibo.BIN")
        #expect(library.addTag(to: game, title: "Test amiibo", subtitle: "Test note", data: attachment.data, photo: Data([4, 5, 6])))
        let tag = try #require(library.tags.first(where: { $0.gameID == game.id }))
        library.toggleFavourite(tag)

        let reopened = AmiiboLibrary(url: url)
        #expect(reopened.favouriteTags.map(\.id) == [tag.id])
        #expect(reopened.file(for: tag) == data)
        #expect(reopened.image(for: game) == Data([1, 2, 3]))
        #expect(reopened.image(for: tag) == Data([4, 5, 6]))
        let snapshot = try #require(try reopened.makeExport())
        let exported = try JSONDecoder().decode(LibraryExportSnapshot.Manifest.self, from: snapshot.manifest)
        let folderPhoto = try #require(exported.games.first?.photoPath)
        let tagPhoto = try #require(exported.entries.first?.photoPath)
        #expect(snapshot.photos[folderPhoto] == Data([1, 2, 3]))
        #expect(snapshot.photos[tagPhoto] == Data([4, 5, 6]))
        reopened.toggleFavourite(tag)
        #expect(AmiiboLibrary(url: url).favouriteTags.isEmpty)
    }

    @MainActor
    @Test(arguments: [false, true])
    func gameDeletionPersistsAndRemovesItsTagsAndFiles(seedGame: Bool) throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = try CatalogFixture.library(url: url)
        if !seedGame { library.addGame(title: "Custom game", subtitle: "") }
        let game = try #require(library.games.first { seedGame ? $0.id == "zelda-botw" : $0.title == "Custom game" })
        #expect(library.addTag(to: game, title: "Imported tag", subtitle: "", data: Data([0x04])))
        let tag = try #require(library.tags.first { $0.gameID == game.id && $0.title == "Imported tag" })
        library.toggleFavourite(tag)

        library.deleteGame(game)

        let reopened = try CatalogFixture.library(url: url)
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
        let library = try CatalogFixture.library(url: url)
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

        let reopened = try CatalogFixture.library(url: url)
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
        let library = try CatalogFixture.library(url: url)
        let original = try #require(library.tags.first { $0.id == "ocarina-link" })
        let tears = try #require(library.tags.first { $0.id == "totk-ocarina-link" })
        let game = try #require(library.game(for: tears))
        let bytes = Data([0x04, 0x20])

        #expect(library.attach(bytes, to: original))
        library.toggleFavourite(tears)
        #expect(library.isFavourite(original))
        #expect(library.favouriteTags.map(\.id) == [tears.id])
        #expect(library.favouriteGames.map(\.id) == [game.id])
        #expect(library.tags(in: game, favouritesOnly: true).map(\.id) == [tears.id])
        #expect(library.file(for: tears) == bytes)

        library.deleteGame(game)
        #expect(library.game(id: game.id) == nil)
        #expect(library.tags(in: game).isEmpty)
        #expect(library.favouriteGames.map(\.id) == [original.gameID])
        #expect(library.isFavourite(original))
        let reopened = try CatalogFixture.library(url: url)
        #expect(reopened.favouriteTags.map(\.id) == [original.id])
        #expect(reopened.file(for: original) == bytes)
    }

    @MainActor
    @Test(arguments: [false, true])
    func movingTagKeepsItsFileAndFavouriteAndDoesNotResurrectAfterDeletion(isCatalogTag: Bool) throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "library.json")
        let library = try CatalogFixture.library(url: url)
        let source = try #require(library.games.first { $0.id == "zelda-botw" })
        library.addGame(title: "Destination", subtitle: "")
        let destination = try #require(library.games.first { $0.title == "Destination" })
        if !isCatalogTag {
            #expect(library.addTag(to: source, title: "Imported", subtitle: "", data: Data([0x04])))
        }
        let tag = try #require(library.tags.first { isCatalogTag ? $0.id == "ocarina-link" : $0.title == "Imported" })
        let originalFile = try #require(library.file(for: tag))
        library.toggleFavourite(tag)

        #expect(!library.editTag(tag, title: tag.title, subtitle: tag.subtitle, data: nil, destinationID: "missing"))
        #expect(library.tags.first { $0.id == tag.id }?.gameID == source.id)
        #expect(library.editTag(tag, title: tag.title, subtitle: tag.subtitle, data: nil, destinationID: destination.id))

        // 재실행하기 전에도 두 폴더와 즐겨찾기의 인덱스가 같은 변경을 반영해야 한다.
        #expect(!library.tags(in: source).contains { $0.id == tag.id })
        #expect(library.tags(in: destination).map(\.id) == [tag.id])
        #expect(library.tags(in: destination, favouritesOnly: true).map(\.id) == [tag.id])
        #expect(library.favouriteGames.map(\.id) == [destination.id])

        let reopened = try CatalogFixture.library(url: url)
        let moved = try #require(reopened.favouriteTags.first { $0.id == tag.id })
        #expect(moved.gameID == destination.id)
        #expect(reopened.file(for: moved) == originalFile)
        #expect(reopened.tags.count { $0.id == tag.id } == 1)
        if isCatalogTag {
            #expect(reopened.tags.first { $0.id == "totk-ocarina-link" }?.gameID == "zelda-totk")
        }

        reopened.deleteGame(destination)
        let afterDeletion = try CatalogFixture.library(url: url)
        #expect(!afterDeletion.tags.contains { $0.id == tag.id })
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

        let library = try CatalogFixture.library(url: url)
        #expect(library.favouriteTags.map(\.id) == ["mipha"])
        #expect(library.games.contains { $0.id == "zelda-botw" })
        let tag = try #require(library.favouriteTags.first)
        library.toggleFavourite(tag)
        let saved = try JSONDecoder().decode(SavedFavourites.self, from: Data(contentsOf: url))
        #expect(saved.favourites.isEmpty)
    }
}
