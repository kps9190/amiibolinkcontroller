import Foundation
import ZIPFoundation

/// 파일 이름과 무관하게 ZIP 내부 명세로 카탈로그 업데이트와 보관함 복원을 구분한다.
nonisolated enum LibraryImport: Sendable {
    case catalog(CatalogPackage)
    case backup(LibraryBackup)

    private struct Header: Decodable {
        let kind: String?
        let catalogVersion: Int?
    }

    /// 파일 선택과 다운로드 모두 호출한 작업의 취소 상태를 유지하며 메인 액터 밖에서 ZIP을 읽는다.
    @concurrent static func readFile(_ url: URL) async throws -> Self {
        let data = try LibraryFileReader.read(url, limit: LibraryArchive.backupLimit, tooLarge: CatalogPackage.Failure.tooLarge)
        return try Self(data: data)
    }

    init(data: Data) throws {
        guard data.count <= LibraryArchive.backupLimit else { throw CatalogPackage.Failure.tooLarge }
        guard let archive = try? Archive(data: data, accessMode: .read, pathEncoding: nil) else {
            throw CatalogPackage.Failure.invalidPackage
        }
        let entries = archive.filter {
            $0.type == .file && !$0.path.hasPrefix("__MACOSX/") && !$0.path.hasSuffix("/.DS_Store")
        }
        let manifests = entries.filter {
            let parts = $0.path.split(separator: "/", omittingEmptySubsequences: false)
            return (1...2).contains(parts.count) && parts.last == LibraryArchive.manifestName[...]
        }
        guard manifests.count == 1, let entry = manifests.first else { throw CatalogPackage.Failure.invalidPackage }
        let prefix = String(entry.path.dropLast(LibraryArchive.manifestName.count))
        let json = try LibraryArchive.read(entry, from: archive, limit: LibraryArchive.manifestLimit)
        guard let header = try? JSONDecoder().decode(Header.self, from: json) else {
            throw CatalogPackage.Failure.invalidPackage
        }

        // 개인 백업은 로컬 보관함에 병합하고, 배포용 카탈로그만 버전을 비교해 교체한다.
        if header.kind == LibraryExportSnapshot.Manifest.exportKind {
            guard header.catalogVersion == nil else { throw CatalogPackage.Failure.invalidPackage }
            self = .backup(try LibraryBackup(archive: archive, entries: entries, prefix: prefix,
                                             json: json, limit: LibraryArchive.backupLimit))
        } else {
            guard header.catalogVersion != nil else { throw CatalogPackage.Failure.invalidPackage }
            guard data.count <= CatalogPackage.maximumSize else { throw CatalogPackage.Failure.tooLarge }
            self = .catalog(try CatalogPackage(archive: archive, entries: entries, prefix: prefix, manifest: json))
        }
    }
}
