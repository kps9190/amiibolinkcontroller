import Foundation
import Observation

@MainActor
@Observable
final class AmiiboLibrary {
    private let url: URL
    private let korean: Bool
    private var catalogStore: AmiiboCatalogStore?
    private var catalog = AmiiboCatalog.empty
    private(set) var catalogVersion: Int?
    private var contents = LibraryContents()
    private var loadError: Error?
    var errorMessage: String?

    init(url: URL? = nil, persistentCatalog: Bool = false,
         language: String = Bundle.main.preferredLocalizations.first ?? "en",
         catalogBundle: Bundle = .main) {
        self.url = url ?? URL.applicationSupportDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "AmiLoop", directoryHint: .isDirectory)
            .appending(path: "amiibo-library.json")
        korean = language.lowercased().hasPrefix("ko")

        prepareCatalog(persistent: persistentCatalog, bundle: catalogBundle)
        loadLocalContents()
    }

    private func prepareCatalog(persistent: Bool, bundle: Bundle) {
        do {
            let store = try AmiiboCatalogStore(inMemory: !persistent)
            catalogStore = store
            if let package = try AmiiboCatalogStore.bundledPackage(in: bundle) {
                do {
                    try store.install(package)
                } catch AmiiboCatalogStore.Failure.alreadyCurrent {
                    // An installed update can be newer than the bundled catalog.
                }
            }
            try loadCatalog(from: store)
        } catch {
            if let catalogStore { try? loadCatalog(from: catalogStore) }
            errorMessage = error.localizedDescription
        }
    }

    private func loadLocalContents() {
        do {
            contents = try JSONDecoder().decode(LibraryContents.self, from: Data(contentsOf: self.url))
            contents.favourites.subtract(catalog.games.map(\.id))
            contents.favourites.subtract(contents.games.map(\.id))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return
        } catch {
            loadError = error
            errorMessage = String(localized: "저장한 데이터 목록을 열 수 없습니다.")
        }
    }

    var games: [AmiiboGame] {
        let current = catalog.games + contents.games
        var ids = Set(current.map(\.id))
        let editedGames = (contents.editedTags ?? [:]).values.map(\.game).sorted { $0.id < $1.id }
        let retained = editedGames.filter { ids.insert($0.id).inserted }
        return (current + retained).filter { contents.deletedGameIDs?.contains($0.id) != true }
    }
    var tags: [AmiiboTag] {
        let edited = contents.editedTags ?? [:]
        let ids = Set(catalog.tags.map(\.id))
        let retained = edited.values.map(\.tag).filter { !ids.contains($0.id) }.sorted { $0.id < $1.id }
        let catalogTags = catalog.tags.map { edited[$0.id]?.tag ?? $0 } + retained
        return catalogTags.filter {
            contents.deletedGameIDs?.contains($0.gameID) != true && contents.deletedTagIDs?.contains($0.id) != true
        } + contents.tags
    }
    var favouriteTags: [AmiiboTag] { tags.filter { contents.favourites.contains($0.id) } }

    func game(for tag: AmiiboTag) -> AmiiboGame? { games.first { $0.id == tag.gameID } }
    func isFavourite(_ tag: AmiiboTag) -> Bool { favouriteTags.contains { $0.dataID == tag.dataID } }
    func file(for tag: AmiiboTag) -> Data? { contents.files[tag.dataID] ?? catalog.binaries[tag.dataID] }
    func image(for game: AmiiboGame) -> Data? { catalog.gameImages[game.id] }
    func image(for tag: AmiiboTag) -> Data? { catalog.itemImages[tag.dataID] }

    func importCatalog(_ package: CatalogPackage) throws {
        guard let catalogStore else { throw AmiiboCatalogStore.Failure.invalid }
        try catalogStore.install(package)
        try loadCatalog(from: catalogStore)
    }

    private func loadCatalog(from store: AmiiboCatalogStore) throws {
        catalog = try store.load(korean: korean)
        let version = try store.version
        catalogVersion = version > 0 ? version : nil
    }

    func makeExport() throws -> LibraryExportSnapshot? {
        if let loadError { throw loadError }
        let customIDs = Set(contents.tags.map(\.id)).union((contents.editedTags ?? [:]).keys)
        let included = tags.filter { customIDs.contains($0.id) || contents.files[$0.dataID] != nil }
        guard !included.isEmpty else { return nil }

        return try LibraryExportSnapshot(games: games, tags: included, files: contents.files)
    }

    func toggleFavourite(_ tag: AmiiboTag) {
        let matching = favouriteTags.filter { $0.dataID == tag.dataID }
        update { next in
            if matching.isEmpty {
                next.favourites.insert(tag.id)
            } else {
                next.favourites.subtract(matching.map(\.id))
            }
        }
    }

    func removeFavourite(_ tag: AmiiboTag) {
        let matching = favouriteTags.filter { $0.dataID == tag.dataID }
        update { $0.favourites.subtract(matching.map(\.id)) }
    }

    func addGame(title: String, subtitle: String) {
        update { $0.games.append(AmiiboGame(id: UUID().uuidString, title: title, subtitle: subtitle)) }
    }

    func deleteGame(_ game: AmiiboGame) {
        let currentTags = tags
        let removed = currentTags.filter { $0.gameID == game.id }
        let remaining = currentTags.filter { $0.gameID != game.id }
        update { next in
            if catalog.games.contains(where: { $0.id == game.id })
                || next.editedTags?.values.contains(where: { $0.game.id == game.id }) == true {
                next.deletedGameIDs = (next.deletedGameIDs ?? []).union([game.id])
            }
            next.games.removeAll { $0.id == game.id }
            // Removing an edit must not bring back the entry in its original folder.
            let editedIDs = removed.map(\.id).filter { next.editedTags?[$0] != nil }
            if !editedIDs.isEmpty {
                next.deletedTagIDs = (next.deletedTagIDs ?? []).union(editedIDs)
            }
            next.removeTags(removed, keeping: remaining)
        }
    }

    func deleteTag(_ tag: AmiiboTag) {
        let remaining = tags.filter { $0.id != tag.id }
        update { next in
            if catalog.tags.contains(where: { $0.id == tag.id }) || next.editedTags?[tag.id] != nil {
                next.deletedTagIDs = (next.deletedTagIDs ?? []).union([tag.id])
            }
            next.removeTags([tag], keeping: remaining)
        }
    }

    @discardableResult
    func addTag(to game: AmiiboGame, title: String, subtitle: String, data: Data) -> Bool {
        guard !data.isEmpty else { return false }
        let tag = AmiiboTag(id: UUID().uuidString, gameID: game.id, title: title, subtitle: subtitle)
        return update {
            $0.tags.append(tag)
            $0.files[tag.dataID] = data
        }
    }

    @discardableResult
    func attach(_ data: Data, to tag: AmiiboTag) -> Bool {
        update { $0.files[tag.dataID] = data }
    }

    @discardableResult
    func editTag(_ tag: AmiiboTag, title: String, subtitle: String, data: Data?,
                 destinationID: AmiiboGame.ID? = nil) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, data?.isEmpty != true,
              let current = tags.first(where: { $0.id == tag.id }),
              let game = games.first(where: { $0.id == (destinationID ?? current.gameID) }) else { return false }
        let revised = AmiiboTag(id: current.id, gameID: game.id, title: title,
                                subtitle: subtitle, sharedID: current.sharedID,
                                alternateTitle: title == current.title ? current.alternateTitle : nil)
        let binary = data ?? file(for: current)
        return update { next in
            if let index = next.tags.firstIndex(where: { $0.id == current.id }) {
                next.tags[index] = revised
            } else {
                if next.editedTags == nil { next.editedTags = [:] }
                next.editedTags?[current.id] = LibraryContents.EditedTag(tag: revised, game: game)
            }
            if let binary { next.files[current.dataID] = binary }
        }
    }

    @discardableResult
    private func update(_ change: (inout LibraryContents) -> Void) -> Bool {
        guard loadError == nil else {
            errorMessage = String(localized: "저장한 목록을 열 수 없어 변경사항을 저장하지 못했습니다.")
            return false
        }
        var next = contents
        change(&next)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: url, options: .atomic)
            contents = next
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
