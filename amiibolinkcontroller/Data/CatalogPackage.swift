import Foundation
import ZIPFoundation

nonisolated struct CatalogPackage: Sendable {
    enum Failure: LocalizedError {
        case invalidPackage
        case tooLarge
        case invalidAddress
        case downloadFailed

        var errorDescription: String? {
            switch self {
            case .invalidPackage: String(localized: "올바른 데이터 업데이트 ZIP 파일을 선택해 주세요.")
            case .tooLarge: String(localized: "데이터 업데이트 파일이 너무 큽니다.")
            case .invalidAddress: String(localized: "올바른 HTTPS 서버 주소를 입력해 주세요.")
            case .downloadFailed: String(localized: "서버에서 업데이트 파일을 받을 수 없습니다.")
            }
        }
    }

    static let maximumSize = 16 * 1024 * 1024

    let manifest: Data
    let binaries: [String: Data]

    init(data: Data) throws {
        guard data.count <= Self.maximumSize else { throw Failure.tooLarge }
        guard let archive = try? Archive(data: data, accessMode: .read, pathEncoding: nil) else {
            throw Failure.invalidPackage
        }
        let entries = archive.filter {
            $0.type == .file && !$0.path.hasPrefix("__MACOSX/")
        }
        let manifests = entries.filter {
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
            let actualID = binary[0x54..<0x5c].map { String(format: "%02x", Int($0)) }.joined()
            guard id == actualID else { throw Failure.invalidPackage }
            totalSize += binary.count
            guard totalSize <= Self.maximumSize else { throw Failure.tooLarge }
            files[id] = binary
        }
        guard !files.isEmpty else { throw Failure.invalidPackage }
        binaries = files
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
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.url?.scheme?.lowercased() == "https" else { throw Failure.downloadFailed }
        guard http.expectedContentLength <= Int64(maximumSize) else { throw Failure.tooLarge }
        var data = Data()
        for try await byte in bytes {
            guard data.count < maximumSize else { throw Failure.tooLarge }
            data.append(byte)
        }
        return try Self(data: data)
    }

    private static func read(_ entry: Entry, from archive: Archive, limit: Int) throws -> Data {
        guard entry.uncompressedSize > 0, entry.uncompressedSize <= limit else { throw Failure.invalidPackage }
        var data = Data()
        let checksum = try archive.extract(entry) { chunk in
            guard chunk.count <= limit - data.count else { throw Failure.tooLarge }
            data.append(chunk)
        }
        guard data.count == entry.uncompressedSize, checksum == entry.checksum else { throw Failure.invalidPackage }
        return data
    }
}
