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

    private static let maximumFileSize = 128 * 1024 * 1024

    static func readFile(_ url: URL) throws -> Self {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            guard chunk.count <= maximumFileSize - data.count else { throw CatalogPackage.Failure.tooLarge }
            data.append(chunk)
        }
        return try Self(data: data)
    }

    init(data: Data) throws {
        guard data.count <= Self.maximumFileSize else { throw CatalogPackage.Failure.tooLarge }
        guard let archive = try? Archive(data: data, accessMode: .read, pathEncoding: nil) else {
            throw CatalogPackage.Failure.invalidPackage
        }
        let entries = archive.filter {
            $0.type == .file && !$0.path.hasPrefix("__MACOSX/") && !$0.path.hasSuffix("/.DS_Store")
        }
        let manifests = entries.filter {
            let parts = $0.path.split(separator: "/", omittingEmptySubsequences: false)
            return (1...2).contains(parts.count) && parts.last == "catalog.json"
        }
        guard manifests.count == 1, let entry = manifests.first else { throw CatalogPackage.Failure.invalidPackage }
        let prefix = String(entry.path.dropLast("catalog.json".count))
        let json = try CatalogPackage.read(entry, from: archive, limit: 8 * 1024 * 1024)
        guard let header = try? JSONDecoder().decode(Header.self, from: json) else {
            throw CatalogPackage.Failure.invalidPackage
        }

        // 개인 백업은 로컬 보관함에 병합하고, 배포용 카탈로그만 버전을 비교해 교체한다.
        if header.kind == LibraryExportSnapshot.Manifest.exportKind {
            guard header.catalogVersion == nil else { throw CatalogPackage.Failure.invalidPackage }
            self = .backup(try LibraryBackup(archive: archive, entries: entries, prefix: prefix,
                                             json: json, limit: Self.maximumFileSize))
        } else {
            guard header.catalogVersion != nil else { throw CatalogPackage.Failure.invalidPackage }
            guard data.count <= CatalogPackage.maximumSize else { throw CatalogPackage.Failure.tooLarge }
            self = .catalog(try CatalogPackage(archive: archive, entries: entries, prefix: prefix, manifest: json))
        }
    }
}

nonisolated struct LibraryBackup: Sendable {
    typealias Failure = CatalogPackage.Failure

    let manifest: LibraryExportSnapshot.Manifest
    let files: [String: Data]
    let photos: [String: Data]

    init(archive: Archive, entries: [Entry], prefix: String, json: Data, limit: Int) throws {
        guard let manifest = try? JSONDecoder().decode(LibraryExportSnapshot.Manifest.self, from: json),
              manifest.schemaVersion == 1, !manifest.games.isEmpty else { throw Failure.invalidPackage }

        // 압축을 디스크에 풀지 않고 명세가 가리키는 파일만 읽는다.
        var byPath: [String: Entry] = [:]
        for entry in entries where entry.path.hasPrefix(prefix) {
            let path = String(entry.path.dropFirst(prefix.count))
            guard byPath.updateValue(entry, forKey: path) == nil else { throw Failure.invalidPackage }
        }

        var remaining = limit - json.count
        func read(_ path: String, folder: String, ext: String, maxBytes: Int) throws -> Data {
            let parts = path.split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, parts[0] == folder, path.hasSuffix("." + ext),
                  !path.contains("\\"), let file = byPath[path] else { throw Failure.invalidPackage }
            guard file.uncompressedSize <= remaining else { throw Failure.tooLarge }
            let data = try CatalogPackage.read(file, from: archive, limit: maxBytes)
            remaining -= data.count
            return data
        }

        var photos: [String: Data] = [:]
        func readPhoto(_ path: String?) throws {
            guard let path, photos[path] == nil else { return }
            let ext = (path as NSString).pathExtension
            guard ["jpg", "png", "webp"].contains(ext) else { throw Failure.invalidPackage }
            let photo = try read(path, folder: "photos", ext: ext, maxBytes: 2 * 1024 * 1024)
            guard CatalogPackage.isSupportedImage(photo) else { throw Failure.invalidPackage }
            photos[path] = photo
        }

        var gameIDs = Set<String>()
        for game in manifest.games {
            guard !game.id.isEmpty, gameIDs.insert(game.id).inserted,
                  !game.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw Failure.invalidPackage
            }
            try readPhoto(game.photoPath)
        }

        var entryIDs = Set<String>()
        var files: [String: Data] = [:]
        var shared: [String: LibraryExportSnapshot.Entry] = [:]
        for item in manifest.entries {
            guard !item.id.isEmpty, entryIDs.insert(item.id).inserted, !item.dataId.isEmpty,
                  gameIDs.contains(item.gameId), let path = item.binPath,
                  !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw Failure.invalidPackage
            }
            if let previous = shared[item.dataId] {
                guard previous.binPath == path, previous.photoPath == item.photoPath else {
                    throw Failure.invalidPackage
                }
                continue
            }
            shared[item.dataId] = item
            files[item.dataId] = try read(path, folder: "bins", ext: "bin", maxBytes: 64 * 1024)
            try readPhoto(item.photoPath)
        }
        self.manifest = manifest
        self.files = files
        self.photos = photos
    }
}
