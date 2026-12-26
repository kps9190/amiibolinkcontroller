import Foundation
import Observation

/// 배포 카탈로그와 사용자가 저장한 변경분을 합쳐 화면에 제공한다.
/// 화면이 저장소를 직접 변경하면 검색과 즐겨찾기 인덱스가 어긋나므로 변경은 이 객체를 거친다.
@MainActor
@Observable
final class AmiiboLibrary {
    private let korean: Bool
    private var catalogStore: AmiiboCatalogStore?
    private var catalog = AmiiboCatalog.empty
    private(set) var catalogVersion: Int?
    // 초기화 전 폴더 선택과 아직 읽고 있는 ZIP이 새 보관함에 적용되지 않도록 구분한다.
    private(set) var resetID = UUID()
    private var contents = LibraryContents()
    private var index = LibraryIndex.empty
    private var favourites = FavouriteIndex(library: .empty, rowIDs: [])
    private var loadError: Error?
    var errorMessage: String?

    /// 앱은 기존 AmiiboCatalog 저장소를 연다. 테스트에서 지정한 JSON URL은 이전 입력 경로이며
    /// 같은 경로에 .store를 붙인 독립 DB를 사용한다. 경로가 없는 미리보기는 메모리에서만 동작한다.
    init(url: URL? = nil, persistentCatalog: Bool = false,
         language: String = Bundle.main.preferredLocalizations.first ?? "en") {
        korean = language.lowercased().hasPrefix("ko")
        do {
            let store = try AmiiboCatalogStore(inMemory: url == nil && !persistentCatalog,
                                               url: url?.appendingPathExtension("store"))
            try loadCatalog(from: store)
            if url != nil || persistentCatalog {
                let legacyURL = url ?? URL.applicationSupportDirectory
                    .appending(path: Bundle.main.bundleIdentifier ?? "AmiLoop", directoryHint: .isDirectory)
                    .appending(path: "amiibo-library.json")
                contents = try LegacyLibrary(url: legacyURL).migrate(into: store.userLibrary,
                                                                    catalogVersion: catalogVersion ?? 0)
            }
            catalogStore = store
            try removeFolderFavourites()
        } catch {
            // 열기 또는 이전에 실패한 보관함을 빈 목록으로 덮어쓰지 않는다.
            loadError = error
            errorMessage = String(localized: "저장한 데이터 목록을 열 수 없습니다.")
        }
        refresh(.rows)
    }

    // MARK: - 카탈로그 및 사용자 저장소

    /// 구버전 폴더 즐겨찾기는 배포 폴더가 처음 유입될 때도 정리한다.
    private func removeFolderFavourites() throws {
        guard !contents.favourites.isEmpty else { return }
        var next = contents
        next.favourites.subtract(catalog.games.map(\.id))
        next.favourites.subtract(contents.games.map(\.id))
        if next.favourites != contents.favourites {
            try writableStore().userLibrary.save(from: contents, to: next, change: .favourites)
            contents = next
        }
    }

    private func writableStore() throws -> AmiiboCatalogStore {
        if let loadError { throw loadError }
        guard let catalogStore else { throw AmiiboCatalogStore.Failure.invalid }
        return catalogStore
    }

    /// 배포본 교체와 개인 백업 병합은 각각 자신의 레코드만 변경한다.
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
        let catalogStore = try writableStore()
        try catalogStore.install(package)
        try loadCatalog(from: catalogStore)
        defer { refresh(.rows) }
        try removeFolderFavourites()
    }

    private func loadCatalog(from store: AmiiboCatalogStore) throws {
        catalog = try store.load(korean: korean)
        let version = try store.version
        catalogVersion = version > 0 ? version : nil
    }

    /// 배포본과 사용자 변경분을 동시에 지운 뒤 화면을 갱신한다. 기기 이력·설정·내보낸 ZIP은 유지한다.
    func resetCatalog() throws {
        try writableStore().reset()
        catalog = .empty
        catalogVersion = nil
        contents = LibraryContents()
        errorMessage = nil
        refresh(.rows)
        resetID = UUID()
    }

    // MARK: - 화면에서 사용하는 목록

    var games: [AmiiboGame] { index.games }
    var tags: [AmiiboTag] { index.tags }
    var favouriteGames: [AmiiboGame] { favourites.games }
    var favouriteTags: [AmiiboTag] { favourites.tags }

    func game(id: AmiiboGame.ID?) -> AmiiboGame? {
        id.flatMap { index.gamesByID[$0] }
    }

    /// 같은 BIN이 여러 폴더에 있어도 즐겨찾기로 선택된 행이 있는 폴더만 연다.
    func favouriteGame(id: AmiiboGame.ID?) -> AmiiboGame? {
        guard let id, favourites.tagsByGame[id] != nil else { return nil }
        return index.gamesByID[id]
    }

    func game(for tag: AmiiboTag) -> AmiiboGame? { game(id: tag.gameID) }

    func tags(in game: AmiiboGame, favouritesOnly: Bool = false) -> [AmiiboTag] {
        let grouped = favouritesOnly ? favourites.tagsByGame : index.tagsByGame
        return grouped[game.id] ?? []
    }

    func isFavourite(_ tag: AmiiboTag) -> Bool { favourites.rowIDsByDataID[tag.dataID] != nil }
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

    /// 별표 조회는 dataID 단위지만 등록할 때는 사용자가 선택한 폴더의 행 ID를 기록한다.
    /// 같은 BIN을 가리키는 다른 행에서 해제해도 기존 선택이 남지 않도록 removeFavourite를 거친다.
    func toggleFavourite(_ tag: AmiiboTag) {
        if isFavourite(tag) {
            removeFavourite(tag)
        } else {
            update(.favourites) { $0.favourites.insert(tag.id) }
        }
    }

    func removeFavourite(_ tag: AmiiboTag) {
        guard let ids = favourites.rowIDsByDataID[tag.dataID] else { return }
        update(.favourites) { $0.favourites.subtract(ids) }
    }

    @discardableResult
    func addGame(title: String, subtitle: String, photo: Data? = nil) -> Bool {
        let game = AmiiboGame(id: UUID().uuidString, title: title, subtitle: subtitle)
        return update { next in
            next.games.append(game)
            next.setGamePhoto(photo, for: game.id)
        }
    }

    /// 현재 폴더에 보이는 행만 제거한다. 이미 다른 폴더로 이동한 편집본은 원본 폴더와 함께 지우지 않는다.
    func deleteGame(_ game: AmiiboGame) {
        let removed = tags(in: game)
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
            next.removeTags(removed, from: index.tags)
        }
    }

    func deleteTag(_ tag: AmiiboTag) {
        update { next in
            if catalog.tags.contains(where: { $0.id == tag.id }) || next.editedTags?[tag.id] != nil {
                next.deletedTagIDs = (next.deletedTagIDs ?? []).union([tag.id])
            }
            next.removeTags([tag], from: index.tags)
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
        update(.files) { $0.files[tag.dataID] = data }
    }

    /// 화면을 연 이후 행이 삭제됐을 수 있으므로 ID로 다시 조회한다. 이동해도 행과 데이터의 ID는 유지한다.
    /// BIN을 바꾸지 않아도 현재 파일을 로컬에 보존한다. 교체하면 같은 dataID의 다른 행에도 반영된다.
    @discardableResult
    func editTag(_ tag: AmiiboTag, title: String, subtitle: String, data: Data?,
                 destinationID: AmiiboGame.ID? = nil, photo: Data? = nil) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, data?.isEmpty != true,
              let current = index.tag(id: tag.id),
              let game = game(id: destinationID ?? current.gameID) else { return false }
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

    // MARK: - 저장 및 목록 갱신

    /// 변경 후 무효화할 인덱스의 범위다. 행의 이름·설명·폴더 변경은 rows, 별표는 favourites,
    /// 목록의 구성과 검색어에 영향을 주지 않는 파일 교체만 files를 사용한다.
    private typealias Change = UserLibraryStore.Change

    /// 목록을 바꾸는 작업이 기본값이다. 별 표시나 BIN만 바꿀 때는 폴더별 목록을 다시 만들 필요가 없다.
    private func refresh(_ change: Change) {
        switch change {
        case .rows:
            index = LibraryIndex(catalog: catalog, local: contents)
            fallthrough
        case .favourites:
            favourites = FavouriteIndex(library: index, rowIDs: contents.favourites)
        case .files:
            break
        }
    }

    @discardableResult
    private func update(_ kind: Change = .rows, _ change: (inout LibraryContents) -> Void) -> Bool {
        // 기존 파일을 읽지 못한 상태에서는 빈 목록으로 덮어쓰지 않는다.
        guard loadError == nil else {
            errorMessage = String(localized: "저장한 목록을 열 수 없어 변경사항을 저장하지 못했습니다.")
            return false
        }
        var next = contents
        change(&next)
        do {
            try save(next, change: kind)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func save(_ next: LibraryContents, change: Change = .rows) throws {
        // SwiftData 커밋이 성공한 뒤에만 화면과 검색 인덱스에 반영한다.
        try writableStore().userLibrary.save(from: contents, to: next, change: change)
        contents = next
        refresh(change)
    }
}
