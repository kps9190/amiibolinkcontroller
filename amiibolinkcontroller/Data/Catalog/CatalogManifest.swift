import Foundation

/// 배포 ZIP의 catalog.json 규격이다. 개인 백업은 같은 파일명에 LibraryExportSnapshot.Manifest를 쓴다.
/// schemaVersion은 구조 호환성, catalogVersion은 설치 순서를 결정한다.
struct CatalogManifest: Decodable {
    struct Text: Decodable {
        let en: String
        let ko: String?
    }

    struct Game: Decodable {
        let id: String
        let title: Text
        let summary: Text?
    }

    struct Item: Decodable {
        let id: String
        let title: Text
        let dataId: String?
    }

    /// 하나의 item이 여러 폴더에 등장할 수 있다. 제목은 item에서, 폴더별 설명은 이 연결에서 얻는다.
    struct Entry: Decodable {
        let id: String
        let gameId: String
        let itemId: String
        let summary: Text?
    }

    let schemaVersion: Int
    let catalogVersion: Int
    let games: [Game]
    let items: [Item]
    let entries: [Entry]
}
