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
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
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

    mutating func reviseTag(_ tag: AmiiboTag, in game: AmiiboGame) {
        if let index = tags.firstIndex(where: { $0.id == tag.id }) {
            tags[index] = tag
        } else {
            // 카탈로그 항목은 원본을 건드리지 않고 덮어쓸 값과 대상 폴더를 함께 기록한다.
            if editedTags == nil { editedTags = [:] }
            editedTags?[tag.id] = EditedTag(tag: tag, game: game)
        }
    }

    mutating func removeTags(_ removed: [AmiiboTag], keeping remaining: [AmiiboTag]) {
        guard !removed.isEmpty else { return }
        let ids = Set(removed.map(\.id))
        tags.removeAll { ids.contains($0.id) }

        // 폴더마다 행 ID는 달라도 같은 dataID의 BIN·사진·즐겨찾기는 공유한다.
        // 다른 폴더에 행이 남아 있으면 즐겨찾기를 옮기고, 마지막 행이 지워질 때만 파일을 제거한다.
        var firstRemainingIDByDataID: [String: String] = [:]
        for tag in remaining where firstRemainingIDByDataID[tag.dataID] == nil {
            firstRemainingIDByDataID[tag.dataID] = tag.id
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
