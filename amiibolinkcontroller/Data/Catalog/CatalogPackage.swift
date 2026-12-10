import Foundation
import ImageIO
import Synchronization
import ZIPFoundation

nonisolated struct CatalogPackage: Sendable {
    enum Failure: LocalizedError {
        case invalidPackage
        case tooLarge
        case invalidAddress
        case downloadFailed

        var errorDescription: String? {
            switch self {
            case .invalidPackage: String(localized: "올바른 데이터 업데이트 ZIP 파일을 선택하세요.")
            case .tooLarge: String(localized: "데이터 파일이 너무 큽니다.")
            case .invalidAddress: String(localized: "올바른 서버 주소를 입력하세요.")
            case .downloadFailed: String(localized: "서버에서 업데이트 파일을 받을 수 없습니다.")
            }
        }
    }

    static let maximumSize = 16 * 1024 * 1024

    let manifest: Data
    let binaries: [String: Data]
    let gameImages: [String: Data]
    let itemImages: [String: Data]

    /// 서버와 파일 앱에서 받은 ZIP을 같은 규칙으로 검사한다. 검사를 마친 데이터만 저장소에 전달한다.
    init(data: Data) throws {
        guard data.count <= Self.maximumSize else { throw Failure.tooLarge }
        guard let archive = try? Archive(data: data, accessMode: .read, pathEncoding: nil) else {
            throw Failure.invalidPackage
        }
        let entries = archive.filter {
            $0.type == .file && !$0.path.hasPrefix("__MACOSX/") && !$0.path.hasSuffix("/.DS_Store")
        }
        let manifests = entries.filter {
            // catalog.json은 ZIP 루트 또는 하나의 상위 폴더 아래에 있어야 한다.
            let parts = $0.path.split(separator: "/", omittingEmptySubsequences: false)
            return (1...2).contains(parts.count) && parts.last == "catalog.json"
        }
        guard manifests.count == 1, let entry = manifests.first else { throw Failure.invalidPackage }
        let prefix = entry.path.dropLast("catalog.json".count)
        let binPrefix = prefix + "bins/"
        manifest = try Self.read(entry, from: archive, limit: 8 * 1024 * 1024)

        var totalSize = manifest.count
        var files: [String: Data] = [:]
        for entry in entries where entry.path.hasPrefix(binPrefix) && entry.path.hasSuffix(".bin") {
            let id = String(entry.path.dropFirst(binPrefix.count).dropLast(4))
            guard id.utf8.count == 16, id.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  files[id] == nil, [532, 540, 572].contains(entry.uncompressedSize) else { throw Failure.invalidPackage }
            let binary = try Self.read(entry, from: archive, limit: 572)
            // BIN 파일명에 적힌 ID와 실제 내용의 ID를 비교해 잘못 연결된 데이터를 거른다.
            let actualID = binary[0x54..<0x5c].map { String(format: "%02x", Int($0)) }.joined()
            guard id == actualID else { throw Failure.invalidPackage }
            totalSize += binary.count
            guard totalSize <= Self.maximumSize else { throw Failure.tooLarge }
            files[id] = binary
        }
        guard !files.isEmpty else { throw Failure.invalidPackage }
        binaries = files

        let imagePrefix = prefix + "images/"
        var games: [String: Data] = [:]
        var items: [String: Data] = [:]
        for entry in entries where entry.path.hasPrefix(imagePrefix) {
            let path = entry.path.dropFirst(imagePrefix.count).split(separator: "/", omittingEmptySubsequences: false)
            guard path.count == 2, path[0] == "games" || path[0] == "items" else { throw Failure.invalidPackage }
            let filename = String(path[1]) as NSString
            let id = filename.deletingPathExtension
            let ext = filename.pathExtension.lowercased()
            guard !id.isEmpty, id != ".", id != "..", ["jpg", "jpeg", "png", "webp"].contains(ext),
                  (path[0] == "games" ? games[id] : items[id]) == nil else { throw Failure.invalidPackage }
            let image = try Self.read(entry, from: archive, limit: 256 * 1024)
            totalSize += image.count
            guard totalSize <= Self.maximumSize else { throw Failure.tooLarge }
            guard Self.isSupportedImage(image) else { throw Failure.invalidPackage }
            if path[0] == "games" { games[id] = image }
            else { items[id] = image }
        }
        gameImages = games
        itemImages = items
    }

    static func readFile(_ url: URL) throws -> Self {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while data.count <= maximumSize {
            let chunk = try handle.read(upToCount: min(64 * 1024, maximumSize + 1 - data.count))
            guard let chunk, !chunk.isEmpty else { break }
            data.append(chunk)
        }
        return try Self(data: data)
    }

    static func downloadURL(from address: String) throws -> URL {
        let input = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = input.contains("://") ? input : "https://" + input
        guard var components = URLComponents(string: text),
              components.scheme?.lowercased() == "https", let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil else { throw Failure.invalidAddress }
        if components.path.isEmpty || components.path.hasSuffix("/") {
            if !components.path.hasSuffix("/") { components.path += "/" }
            components.path += "catalog.zip"
        } else if (components.path as NSString).pathExtension.isEmpty {
            components.path += "/catalog.zip"
        }
        guard let url = components.url else { throw Failure.invalidAddress }
        return url
    }

    static func download(from address: String, session: URLSession = .shared) async throws -> Self {
        let url = try downloadURL(from: address)
        let request = URLRequest(url: url, timeoutInterval: 30)
        let limit = DownloadLimit()
        let (file, response): (URL, URLResponse)
        do {
            (file, response) = try await session.download(for: request, delegate: limit)
        } catch {
            if limit.wasExceeded { throw Failure.tooLarge }
            throw error
        }
        defer { try? FileManager.default.removeItem(at: file) }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.url?.scheme?.lowercased() == "https" else { throw Failure.downloadFailed }
        guard http.expectedContentLength <= Int64(maximumSize) else { throw Failure.tooLarge }
        return try readFile(file)
    }

    private static func read(_ entry: Entry, from archive: Archive, limit: Int) throws -> Data {
        // ZIP 헤더의 길이와 실제로 풀린 길이를 둘 다 검사하고 내용의 체크섬도 검증한다.
        guard entry.uncompressedSize > 0, entry.uncompressedSize <= limit else { throw Failure.invalidPackage }
        var data = Data()
        let checksum = try archive.extract(entry) { chunk in
            guard chunk.count <= limit - data.count else { throw Failure.tooLarge }
            data.append(chunk)
        }
        guard data.count == entry.uncompressedSize, checksum == entry.checksum else { throw Failure.invalidPackage }
        return data
    }

    private static func isSupportedImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source) as String?,
              ["public.jpeg", "public.png", "org.webmproject.webp"].contains(type),
              CGImageSourceGetCount(source) == 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return false }
        return (1...1024).contains(width) && (1...1024).contains(height)
    }
}

private nonisolated final class DownloadLimit: NSObject, URLSessionDownloadDelegate {
    // Content-Length가 없더라도 다운로드 도중 실제로 받은 크기가 한도를 넘으면 취소한다.
    private let exceeded = Mutex(false)

    var wasExceeded: Bool { exceeded.withLock { $0 } }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        let maximumSize = Int64(CatalogPackage.maximumSize)
        guard totalBytesWritten > maximumSize || totalBytesExpectedToWrite > maximumSize else { return }
        exceeded.withLock { $0 = true }
        downloadTask.cancel()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {}
}
