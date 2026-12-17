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
         language: String = Bundle.main.preferredLocalizations.first ?? "en") {
        self.url = url ?? URL.applicationSupportDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "AmiLoop", directoryHint: .isDirectory)
            .appending(path: "amiibo-library.json")
        korean = language.lowercased().hasPrefix("ko")

        prepareCatalog(persistent: persistentCatalog)
        loadLocalContents()
    }

    // MARK: - 카탈로그 및 로컬 저장소

    // 처음에는 빈 저장소를 사용하고 사용자가 가져온 카탈로그만 다시 읽는다.
    private func prepareCatalog(persistent: Bool) {
        do {
            let store = try AmiiboCatalogStore(inMemory: !persistent)
            catalogStore = store
            try loadCatalog(from: store)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadLocalContents() {
        do {
            contents = try LibraryContents.load(from: url)
            // 이전 버전에서 폴더 자체에 붙인 즐겨찾기는 개별 데이터 즐겨찾기와 함께 표시하지 않는다.
            contents.favourites.subtract(catalog.games.map(\.id))
            contents.favourites.subtract(contents.games.map(\.id))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return
        } catch {
            loadError = error
            errorMessage = String(localized: "저장한 데이터 목록을 열 수 없습니다.")
        }
    }

    func importPackage(_ package: LibraryImport) throws {
        switch package {
        case .catalog(let catalog):
            try importCatalog(catalog)
        case .backup(let backup):
            if let loadError { throw loadError }
            var next = contents
            next.merge(backup)
            try save(next)
        }
    }

    func importCatalog(_ package: CatalogPackage) throws {
        guard let catalogStore else { throw AmiiboCatalogStore.Failure.invalid }
        try catalogStore.install(package)
        try loadCatalog(from: catalogStore)
        contents.favourites.subtract(catalog.games.map(\.id))
    }

    private func loadCatalog(from store: AmiiboCatalogStore) throws {
        catalog = try store.load(korean: korean)
        let version = try store.version
        catalogVersion = version > 0 ? version : nil
    }

    // MARK: - 화면에서 사용하는 목록

    var games: [AmiiboGame] {
        // 새 카탈로그에 폴더가 없어도 편집한 항목의 보관 위치는 남긴다.
        // 백업을 먼저 복원하고 나중에 같은 카탈로그를 설치해도 ID당 한 번만 표시한다.
        let catalogIDs = Set(catalog.games.map(\.id))
        let current = catalog.games + contents.games.filter { !catalogIDs.contains($0.id) }
        var ids = Set(current.map(\.id))
        let editedGames = (contents.editedTags ?? [:]).values.map(\.game).sorted { $0.id < $1.id }
        let retained = editedGames.filter { ids.insert($0.id).inserted }
        return (current + retained).filter { contents.deletedGameIDs?.contains($0.id) != true }
    }

    var tags: [AmiiboTag] {
        // 서버 목록에 사용자 편집값을 반영하고, 삭제 기록까지 적용한 뒤 로컬 추가 항목을 붙인다.
        let edited = contents.editedTags ?? [:]
        let ids = Set(catalog.tags.map(\.id))
        let retained = edited.values.map(\.tag).filter { !ids.contains($0.id) }.sorted { $0.id < $1.id }
        let localIDs = Set(contents.tags.map(\.id))
        let catalogTags = catalog.tags.map { edited[$0.id]?.tag ?? $0 } + retained
        return catalogTags.filter {
            !localIDs.contains($0.id) && contents.deletedGameIDs?.contains($0.gameID) != true
                && contents.deletedTagIDs?.contains($0.id) != true
        } + contents.tags
    }
    var favouriteTags: [AmiiboTag] { tags.filter { contents.favourites.contains($0.id) } }

    func game(for tag: AmiiboTag) -> AmiiboGame? { games.first { $0.id == tag.gameID } }
    func isFavourite(_ tag: AmiiboTag) -> Bool { favouriteTags.contains { $0.dataID == tag.dataID } }
    func file(for tag: AmiiboTag) -> Data? { contents.files[tag.dataID] ?? catalog.binaries[tag.dataID] }
    func image(for game: AmiiboGame) -> Data? { contents.gamePhotos?[game.id] ?? catalog.gameImages[game.id] }
    func image(for tag: AmiiboTag) -> Data? { contents.tagPhotos?[tag.dataID] ?? catalog.itemImages[tag.dataID] }

    // MARK: - 내보내기

    func makeExport() throws -> LibraryExportSnapshot? {
        if let loadError { throw loadError }
        // 화면과 동일한 목록을 기준으로 내보낸다. 빈 폴더와 이동된 항목은 남고 삭제한 항목은 빠진다.
        let folders = games
        let entries = tags
        guard !folders.isEmpty || !entries.isEmpty else { return nil }
        return try LibraryExportSnapshot(games: folders, tags: entries,
                                         favourites: contents.favourites,
                                         file: { self.file(for: $0) },
                                         gamePhoto: { self.image(for: $0) },
                                         tagPhoto: { self.image(for: $0) })
    }

    // MARK: - 사용자 변경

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

    @discardableResult
    func addGame(title: String, subtitle: String, photo: Data? = nil) -> Bool {
        let game = AmiiboGame(id: UUID().uuidString, title: title, subtitle: subtitle)
        return update { next in
            next.games.append(game)
            next.setGamePhoto(photo, for: game.id)
        }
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
            next.gamePhotos?.removeValue(forKey: game.id)
            // 이동·편집한 항목을 지울 때 원래 카탈로그 폴더에서 다시 나타나지 않도록 삭제 이력도 남긴다.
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
    func addTag(to game: AmiiboGame, title: String, subtitle: String, data: Data, photo: Data? = nil) -> Bool {
        guard !data.isEmpty else { return false }
        let tag = AmiiboTag(id: UUID().uuidString, gameID: game.id, title: title, subtitle: subtitle)
        return update { next in
            next.tags.append(tag)
            next.files[tag.dataID] = data
            next.setTagPhoto(photo, for: tag.dataID)
        }
    }

    @discardableResult
    func attach(_ data: Data, to tag: AmiiboTag) -> Bool {
        update { $0.files[tag.dataID] = data }
    }

    @discardableResult
    func editTag(_ tag: AmiiboTag, title: String, subtitle: String, data: Data?,
                 destinationID: AmiiboGame.ID? = nil, photo: Data? = nil) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, data?.isEmpty != true,
              let current = tags.first(where: { $0.id == tag.id }),
              let game = games.first(where: { $0.id == (destinationID ?? current.gameID) }) else { return false }
        let revised = AmiiboTag(id: current.id, gameID: game.id, title: title,
                                subtitle: subtitle, sharedID: current.sharedID,
                                alternateTitle: title == current.title ? current.alternateTitle : nil)
        let binary = data ?? file(for: current)
        return update { next in
            next.reviseTag(revised, in: game)
            if let binary { next.files[current.dataID] = binary }
            next.setTagPhoto(photo, for: current.dataID)
        }
    }

    @discardableResult
    private func update(_ change: (inout LibraryContents) -> Void) -> Bool {
        // 기존 파일을 읽지 못한 상태에서는 빈 목록으로 덮어쓰지 않는다.
        guard loadError == nil else {
            errorMessage = String(localized: "저장한 목록을 열 수 없어 변경사항을 저장하지 못했습니다.")
            return false
        }
        var next = contents
        change(&next)
        do {
            try save(next)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func save(_ next: LibraryContents) throws {
        // 모든 첨부 파일과 목록을 같은 JSON에 원자적으로 저장한 뒤 화면에 반영한다.
        try next.save(to: url)
        contents = next
    }
}
