import Foundation
import ZIPFoundation

/// 내보내기 ZIP의 폴더와 행, 공유 파일 관계를 검증한 후에만 보관함에 병합한다.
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
            let data = try LibraryArchive.read(file, from: archive, limit: maxBytes)
            remaining -= data.count
            return data
        }

        var photos: [String: Data] = [:]
        func readPhoto(_ path: String?) throws {
            guard let path, photos[path] == nil else { return }
            let ext = (path as NSString).pathExtension
            guard ["jpg", "png", "webp"].contains(ext) else { throw Failure.invalidPackage }
            let photo = try read(path, folder: "photos", ext: ext, maxBytes: LibraryArchive.backupImageLimit)
            guard LibraryArchive.isSupportedImage(photo) else { throw Failure.invalidPackage }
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
        /// 같은 dataId라면 BIN과 사진 경로도 같아야 한다. 먼저 나온 행에 따라 결과가 바뀌지 않도록
        /// 경로가 충돌하는 백업은 병합 전에 거부한다.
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
            files[item.dataId] = try read(path, folder: "bins", ext: "bin", maxBytes: LibraryArchive.binaryLimit)
            try readPhoto(item.photoPath)
        }
        self.manifest = manifest
        self.files = files
        self.photos = photos
    }
}
