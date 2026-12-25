import Foundation
import ZIPFoundation

/// ZIP 내부의 파일명, BIN 내용, 사진 형식과 크기를 검사한 결과다. 명세의 ID 관계와
/// 설치 버전 검사는 현재 저장소가 필요한 AmiiboCatalogStore.install에서 이어진다.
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

    static let maximumSize = LibraryArchive.catalogueLimit

    let manifest: Data
    let binaries: [String: Data]
    let gameImages: [String: Data]
    let itemImages: [String: Data]

    init(data: Data) throws {
        guard case let .catalog(package) = try LibraryImport(data: data) else { throw Failure.invalidPackage }
        self = package
    }

    init(archive: Archive, entries: [Entry], prefix: String, manifest: Data) throws {
        let binPrefix = prefix + "bins/"
        self.manifest = manifest

        var totalSize = manifest.count
        var files: [String: Data] = [:]
        for entry in entries where entry.path.hasPrefix(binPrefix) && entry.path.hasSuffix(".bin") {
            let id = String(entry.path.dropFirst(binPrefix.count).dropLast(4))
            guard id.utf8.count == 16, id.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  files[id] == nil, [532, 540, 572].contains(entry.uncompressedSize) else { throw Failure.invalidPackage }
            let binary = try LibraryArchive.read(entry, from: archive, limit: 572)
            // BIN 파일명에 적힌 ID와 실제 내용의 ID를 비교해 잘못 연결된 데이터를 거른다.
            // ID는 빅 엔디언 8바이트다. 바이트별로 문자열을 만들지 않고 숫자로 비교한다.
            let actualID = binary[0x54..<0x5c].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
            guard UInt64(id, radix: 16) == actualID else { throw Failure.invalidPackage }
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
            let image = try LibraryArchive.read(entry, from: archive, limit: LibraryArchive.catalogueImageLimit)
            totalSize += image.count
            guard totalSize <= Self.maximumSize else { throw Failure.tooLarge }
            guard LibraryArchive.isSupportedImage(image) else { throw Failure.invalidPackage }
            if path[0] == "games" { games[id] = image }
            else { items[id] = image }
        }
        gameImages = games
        itemImages = items
    }

    /// 경로에 확장자가 없으면 서버의 기본 파일명 catalog.zip을 덧붙인다.
    /// 이름이 다른 배포본을 받으려면 파일명까지 포함한 HTTPS 주소를 전달한다.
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
}
