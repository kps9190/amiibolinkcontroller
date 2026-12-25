import Foundation
import Observation

/// 배포 카탈로그와 사용자가 저장한 변경분을 합쳐 화면에 제공한다.
/// 화면이 저장소를 직접 변경하면 검색과 즐겨찾기 인덱스가 어긋나므로 변경은 이 객체를 거친다.
@MainActor
@Observable
final class AmiiboLibrary {
    private let url: URL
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

    /// url은 사용자 JSON 위치만 지정한다. persistentCatalog는 SwiftData의 디스크 사용 여부만 결정한다.
    /// 테스트에서는 임시 JSON 경로를 별도로 전달해야 실제 보관함과 두 저장소가 모두 분리된다.
    init(url: URL? = nil, persistentCatalog: Bool = false,
         language: String = Bundle.main.preferredLocalizations.first ?? "en") {
        self.url = url ?? URL.applicationSupportDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "AmiLoop", directoryHint: .isDirectory)
            .appending(path: "amiibo-library.json")
        korean = language.lowercased().hasPrefix("ko")

        prepareCatalog(persistent: persistentCatalog)
        loadLocalContents()
        refresh(.rows)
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

    /// 첫 실행에서 파일이 없는 경우만 빈 보관함으로 간주한다. 그 밖의 읽기 오류는 loadError에 남겨
    /// 사용자가 알림을 닫은 뒤에도 변경·백업 병합·내보내기로 손상이 확산되는 것을 막는다.
    private func loadLocalContents() {
        do {
            if let catalogStore {
                try LibraryReset(url: url).recoverIfNeeded(in: catalogStore)
            }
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

    /// 카탈로그는 SwiftData에서 버전을 비교하고, 개인 백업은 현재 사용자 변경분의 복사본에 병합한다.
    /// 두 경로는 서로 다른 저장소에 기록되며 둘을 묶는 단일 트랜잭션은 없다.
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
        refresh(.rows)
    }

    private func loadCatalog(from store: AmiiboCatalogStore) throws {
        catalog = try store.load(korean: korean)
        let version = try store.version
        catalogVersion = version > 0 ? version : nil
    }

    /// 사용자 파일은 SwiftData 저장이 끝날 때까지 임시 경로에 보존한다.
    /// 기기 이력과 설정, 파일 앱에 내보낸 백업은 이 보관함의 소유가 아니다.
    func resetCatalog() throws {
        guard let catalogStore else { throw AmiiboCatalogStore.Failure.invalid }
        let reset = LibraryReset(url: url)
        try reset.perform(in: catalogStore)
        catalog = .empty
        catalogVersion = nil
        contents = LibraryContents()
        loadError = nil
        errorMessage = nil
        refresh(.rows)
        resetID = UUID()
        // 저장소가 비워진 뒤 정리 오류가 나더라도 화면에 이전 목록을 다시 노출하지 않는다.
        try reset.discardStagedFile()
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
    private enum Change {
        case rows, favourites, files
    }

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
        // 모든 첨부 파일과 목록을 같은 JSON에 원자적으로 저장한 뒤 화면에 반영한다.
        try next.save(to: url)
        contents = next
        refresh(change)
    }
}
