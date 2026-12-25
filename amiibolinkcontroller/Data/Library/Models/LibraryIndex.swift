import Foundation

/// 화면과 내보내기가 공유하는 보관함 목록. 파일과 사진은 원래 저장소에 두고 목록만 정리한다.
struct LibraryIndex {
    static let empty = Self(catalog: .empty, local: LibraryContents())

    let games: [AmiiboGame]
    let tags: [AmiiboTag]
    let gamesByID: [AmiiboGame.ID: AmiiboGame]
    let tagsByGame: [AmiiboGame.ID: [AmiiboTag]]
    private let offsetByTagID: [AmiiboTag.ID: Int]

    init(catalog: AmiiboCatalog, local: LibraryContents) {
        let edits = local.editedTags ?? [:]
        games = Self.visibleGames(catalog: catalog, local: local, edits: edits)
        tags = Self.visibleTags(catalog: catalog, local: local, edits: edits)
        gamesByID = Dictionary(games.lazy.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        tagsByGame = Dictionary(grouping: tags, by: \.gameID)
        offsetByTagID = Dictionary(tags.enumerated().lazy.map { ($0.element.id, $0.offset) },
                                   uniquingKeysWith: { first, _ in first })
    }

    func tag(id: AmiiboTag.ID) -> AmiiboTag? {
        offsetByTagID[id].map { tags[$0] }
    }

    /// 즐겨찾기 변경 시 선택한 행의 위치만 정렬해 보관함 순서를 보존한다.
    func selectedTags(_ ids: Set<AmiiboTag.ID>) -> [AmiiboTag] {
        guard !ids.isEmpty else { return [] }
        // 선택한 행이 많으면 전체 목록을 한 번 순회하는 편이 정렬보다 저렴하다.
        if ids.count > tags.count / 2 { return tags.filter { ids.contains($0.id) } }
        return ids.compactMap { offsetByTagID[$0] }.sorted().map { tags[$0] }
    }

    private static func visibleGames(catalog: AmiiboCatalog, local: LibraryContents,
                                     edits: [String: LibraryContents.EditedTag]) -> [AmiiboGame] {
        // 카탈로그 순서를 유지하고 백업에만 있는 폴더와 편집한 데이터의 이전 폴더를 뒤에 붙인다.
        var ids = Set(catalog.games.map(\.id))
        var games = catalog.games
        for game in local.games where ids.insert(game.id).inserted {
            games.append(game)
        }
        let retained = edits.values.map(\.game).sorted { $0.id < $1.id }
        for game in retained where ids.insert(game.id).inserted {
            games.append(game)
        }
        if let deleted = local.deletedGameIDs {
            games.removeAll { deleted.contains($0.id) }
        }
        return games
    }

    private static func visibleTags(catalog: AmiiboCatalog, local: LibraryContents,
                                    edits: [String: LibraryContents.EditedTag]) -> [AmiiboTag] {
        // 로컬로 복원한 행을 우선한다. 폴더 이동 후에는 변경된 폴더를 기준으로 삭제 여부를 판단한다.
        if edits.isEmpty, local.tags.isEmpty, local.deletedGameIDs?.isEmpty ?? true,
           local.deletedTagIDs?.isEmpty ?? true {
            return catalog.tags
        }
        let localIDs = Set(local.tags.map(\.id))
        var retained = edits
        var tags: [AmiiboTag] = []
        tags.reserveCapacity(catalog.tags.count + local.tags.count)

        func isVisible(_ tag: AmiiboTag) -> Bool {
            !localIDs.contains(tag.id) && local.deletedGameIDs?.contains(tag.gameID) != true
                && local.deletedTagIDs?.contains(tag.id) != true
        }
        for original in catalog.tags {
            let tag = retained.removeValue(forKey: original.id)?.tag ?? original
            if isVisible(tag) { tags.append(tag) }
        }
        // 새 카탈로그에서 사라져도 사용자가 편집한 행은 남긴다.
        tags += retained.values.map(\.tag).filter(isVisible).sorted { $0.id < $1.id }
        tags += local.tags
        return tags
    }
}

/// 즐겨찾기 목록에는 선택한 행만 표시하지만 별 표시는 같은 BIN을 쓰는 모든 행에 공유한다.
struct FavouriteIndex {
    let games: [AmiiboGame]
    let tags: [AmiiboTag]
    let tagsByGame: [AmiiboGame.ID: [AmiiboTag]]
    let rowIDsByDataID: [String: [AmiiboTag.ID]]

    init(library: LibraryIndex, rowIDs: Set<AmiiboTag.ID>) {
        let selected = library.selectedTags(rowIDs)
        let grouped = Dictionary(grouping: selected, by: \.gameID)
        tags = selected
        tagsByGame = grouped
        games = grouped.isEmpty ? [] : library.games.filter { grouped[$0.id] != nil }
        rowIDsByDataID = selected.reduce(into: [:]) { rows, tag in
            rows[tag.dataID, default: []].append(tag.id)
        }
    }
}
