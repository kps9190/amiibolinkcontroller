import Foundation

/// 내보내기 시작 시점의 폴더, 행, 첨부 파일을 고정한다. ZIP 생성 중 보관함이 바뀌어도 참조가 어긋나지 않는다.
nonisolated struct LibraryExportSnapshot: Sendable {
    struct Game: Codable {
        let id: String
        let name: String
        let subtitle: String?
        let alternateTitle: String?
        let description: String?
        let photoPath: String?
    }

    struct Entry: Codable {
        let id: String
        let gameId: String
        let dataId: String
        let name: String
        let alternateTitle: String?
        let description: String
        let binPath: String?
        let photoPath: String?
    }

    struct Manifest: Codable {
        static let exportKind = "tagcabin-export"
        let kind: String
        let schemaVersion: Int
        let games: [Game]
        let entries: [Entry]
        let favourites: [String]?
    }

    let manifest: Data
    let binaries: [String: Data]
    let photos: [String: Data]

    @MainActor
    init(games: [AmiiboGame], tags: [AmiiboTag], favourites: Set<String>,
         file: (AmiiboTag) -> Data?, gamePhoto: (AmiiboGame) -> Data?,
         tagPhoto: (AmiiboTag) -> Data?) throws {
        // 원본 바이트를 변환하지 않고 가져온 PNG와 WebP에도 맞는 확장자를 붙인다.
        func photoPath(_ name: String, _ photo: Data) -> String {
            let ext = photo.starts(with: [0x89, 0x50, 0x4E, 0x47]) ? "png"
                : photo.starts(with: "RIFF".utf8) ? "webp" : "jpg"
            return "photos/\(name).\(ext)"
        }

        // ZIP 안의 경로는 사용자 입력 대신 순번으로 만들어 파일명 충돌을 피한다.
        var photos: [String: Data] = [:]
        let exportedGames = games.enumerated().map { index, game in
            let path = gamePhoto(game).map { data in
                let path = photoPath("folder-\(index + 1)", data)
                photos[path] = data
                return path
            }
            return Game(id: game.id, name: game.title, subtitle: game.subtitle,
                        alternateTitle: game.alternateTitle, description: game.summary, photoPath: path)
        }

        // 여러 폴더의 항목이 같은 데이터를 가리킬 때 BIN과 사진은 ZIP 안에 한 번씩만 쓴다.
        var binPaths: [String: String] = [:]
        var binaries: [String: Data] = [:]
        var photoPaths: [String: String] = [:]
        let entries = tags.map { tag in
            let dataID = tag.dataID
            if binPaths[dataID] == nil, let file = file(tag) {
                let filename = "tag-\(binaries.count + 1).bin"
                binaries[filename] = file
                binPaths[dataID] = "bins/\(filename)"
            }
            if photoPaths[dataID] == nil, let photo = tagPhoto(tag) {
                let path = photoPath("tag-\(photoPaths.count + 1)", photo)
                photos[path] = photo
                photoPaths[dataID] = path
            }
            return Entry(id: tag.id, gameId: tag.gameID, dataId: dataID,
                         name: tag.title, alternateTitle: tag.alternateTitle,
                         description: tag.subtitle, binPath: binPaths[dataID], photoPath: photoPaths[dataID])
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        manifest = try encoder.encode(Manifest(kind: Manifest.exportKind, schemaVersion: 1,
                                               games: exportedGames, entries: entries,
                                               favourites: tags.map(\.id).filter(favourites.contains)))
        self.binaries = binaries
        self.photos = photos
    }
}
