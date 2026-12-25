import Foundation

/// 서버 카탈로그를 교체한 뒤에도 남아야 하는 사용자 변경분이다.
/// 사진, 삭제 기록, 카탈로그 편집 기록은 이전 JSON에 키가 없어도 불러올 수 있도록 옵셔널로 보관한다.
struct LibraryContents: Codable {
    struct EditedTag: Codable {
        let tag: AmiiboTag
        let game: AmiiboGame
    }

    var games: [AmiiboGame] = []
    var tags: [AmiiboTag] = []
    var favourites: Set<String> = []
    var files: [String: Data] = [:]
    var gamePhotos: [String: Data]?
    var tagPhotos: [String: Data]?
    var deletedGameIDs: Set<String>?
    var deletedTagIDs: Set<String>?
    var editedTags: [String: EditedTag]?

    static func load(from url: URL) throws -> Self {
        try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }

    func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // 저장 중 중단되더라도 다음 실행에서 부분적으로 기록된 JSON을 읽지 않도록 한 번에 교체한다.
        // 사진과 BIN의 Base64 문자열에 포함된 슬래시는 이스케이프할 필요가 없다.
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        try encoder.encode(self).write(to: url, options: .atomic)
    }

    mutating func setGamePhoto(_ photo: Data?, for gameID: AmiiboGame.ID) {
        guard let photo else { return }
        if gamePhotos == nil { gamePhotos = [:] }
        gamePhotos?[gameID] = photo
    }

    mutating func setTagPhoto(_ photo: Data?, for dataID: String) {
        guard let photo else { return }
        if tagPhotos == nil { tagPhotos = [:] }
        tagPhotos?[dataID] = photo
    }

    /// 복원은 ID를 기준으로 빠진 항목을 추가한다. 기존 로컬 행이나 편집본과 충돌하면 그 행의 별표도 유지한다.
    /// 복원된 행은 로컬 항목이 되므로 다음 카탈로그 갱신보다 우선한다.
    mutating func merge(_ backup: LibraryBackup) {
        // 기존 사용자의 변경 사항과 즐겨찾기를 우선하고, 삭제 후 다시 가져온 항목은 복원한다.
        let localGames = Set(games.map(\.id))
        for game in backup.manifest.games where !localGames.contains(game.id) {
            deletedGameIDs?.remove(game.id)
            games.append(AmiiboGame(id: game.id, title: game.name, subtitle: game.subtitle ?? "",
                                    summary: game.description, alternateTitle: game.alternateTitle))
            if let path = game.photoPath { setGamePhoto(backup.photos[path], for: game.id) }
        }

        let localTags = Set(tags.map(\.id))
        let savedFavourites = Set(backup.manifest.favourites ?? [])
        for entry in backup.manifest.entries {
            guard !localTags.contains(entry.id), editedTags?[entry.id] == nil else { continue }
            deletedTagIDs?.remove(entry.id)
            tags.append(AmiiboTag(id: entry.id, gameID: entry.gameId, title: entry.name,
                                  subtitle: entry.description, sharedID: entry.dataId,
                                  alternateTitle: entry.alternateTitle))
            if savedFavourites.contains(entry.id) { favourites.insert(entry.id) }
            if files[entry.dataId] == nil { files[entry.dataId] = backup.files[entry.dataId] }
            if let path = entry.photoPath, tagPhotos?[entry.dataId] == nil {
                setTagPhoto(backup.photos[path], for: entry.dataId)
            }
        }
    }

    mutating func reviseTag(_ tag: AmiiboTag, in game: AmiiboGame) {
        if let index = tags.firstIndex(where: { $0.id == tag.id }) {
            tags[index] = tag
        } else {
            // 카탈로그 항목은 원본을 건드리지 않고 덮어쓸 값과 대상 폴더를 함께 기록한다.
            if editedTags == nil { editedTags = [:] }
            editedTags?[tag.id] = EditedTag(tag: tag, game: game)
        }
    }

    mutating func removeTags(_ removed: [AmiiboTag], from visibleTags: [AmiiboTag]) {
        guard !removed.isEmpty else { return }
        let ids = Set(removed.map(\.id))
        tags.removeAll { ids.contains($0.id) }

        // 폴더마다 행 ID는 달라도 같은 dataID의 BIN·사진·즐겨찾기는 공유한다.
        // 다른 폴더에 행이 남아 있으면 즐겨찾기를 옮기고, 마지막 행이 지워질 때만 파일을 제거한다.
        var unresolved = Set(removed.map(\.dataID))
        var firstRemainingIDByDataID: [String: String] = [:]
        for tag in visibleTags where !ids.contains(tag.id) {
            guard unresolved.remove(tag.dataID) != nil else { continue }
            firstRemainingIDByDataID[tag.dataID] = tag.id
            if unresolved.isEmpty { break }
        }

        for tag in removed {
            editedTags?.removeValue(forKey: tag.id)
            let wasFavourite = favourites.remove(tag.id) != nil
            if let alternateID = firstRemainingIDByDataID[tag.dataID] {
                if wasFavourite { favourites.insert(alternateID) }
            } else {
                files.removeValue(forKey: tag.dataID)
                tagPhotos?.removeValue(forKey: tag.dataID)
            }
        }
    }
}
