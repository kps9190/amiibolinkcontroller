import Foundation

nonisolated struct LibraryExportSnapshot: Sendable {
    struct Game: Codable {
        let id: String
        let name: String
        let description: String?
        let photoPath: String?
    }

    struct Entry: Codable {
        let id: String
        let gameId: String
        let dataId: String
        let name: String
        let description: String
        let binPath: String?
        let photoPath: String?
    }

    struct Manifest: Codable {
        let schemaVersion: Int
        let games: [Game]
        let entries: [Entry]
    }

    let manifest: Data
    let binaries: [String: Data]
    let photos: [String: Data]

    @MainActor
    init(games: [AmiiboGame], tags: [AmiiboTag], files: [String: Data],
         gamePhotos: [String: Data], tagPhotos: [String: Data]) throws {
        // ZIP 안의 경로는 사용자 입력 대신 순번으로 만들어 파일명 충돌을 피한다.
        var photos: [String: Data] = [:]
        let exportedGames = games.enumerated().map { index, game in
            let path = "photos/folder-\(index + 1).jpg"
            let photo = gamePhotos[game.id]
            photos[path] = photo
            return Game(id: game.id, name: game.displayName, description: game.summary,
                        photoPath: photo == nil ? nil : path)
        }

        // 여러 폴더의 항목이 같은 데이터를 가리킬 때 BIN과 사진은 ZIP 안에 한 번씩만 쓴다.
        var binPaths: [String: String] = [:]
        var binaries: [String: Data] = [:]
        var photoPaths: [String: String] = [:]
        let entries = tags.map { tag in
            let dataID = tag.dataID
            if binPaths[dataID] == nil, let file = files[dataID] {
                let filename = "tag-\(binaries.count + 1).bin"
                binaries[filename] = file
                binPaths[dataID] = "bins/\(filename)"
            }
            if photoPaths[dataID] == nil, let photo = tagPhotos[dataID] {
                let path = "photos/tag-\(photoPaths.count + 1).jpg"
                photos[path] = photo
                photoPaths[dataID] = path
            }
            return Entry(id: tag.id, gameId: tag.gameID, dataId: dataID,
                         name: tag.title, description: tag.subtitle, binPath: binPaths[dataID], photoPath: photoPaths[dataID])
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        manifest = try encoder.encode(Manifest(schemaVersion: 1, games: exportedGames, entries: entries))
        self.binaries = binaries
        self.photos = photos
    }
}
