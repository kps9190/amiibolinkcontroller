import Foundation
import ImageIO
import ZIPFoundation

/// 배포 카탈로그와 개인 백업이 공통으로 사용하는 ZIP 규격과 읽기 도구.
/// 한도는 바이트 단위다. 개별 파일의 한도와 전체를 풀었을 때의 합계를 각각 검사한다.
nonisolated struct LibraryArchive {
    typealias Failure = CatalogPackage.Failure

    // 파일 이름은 이미 내보낸 ZIP과의 호환성을 위해 고정한다. 본문의 kind로 형식을 구분한다.
    static let manifestName = "catalog.json"
    private static let manifestLimit = 8 * 1024 * 1024
    static let binaryLimit = 64 * 1024

    // 서버에서는 카탈로그 크기까지만 받고, 파일 앱에서 고른 백업은 더 크게 허용한다.
    static let catalogueLimit = 16 * 1024 * 1024
    static let catalogueImageLimit = 256 * 1024
    static let backupLimit = 128 * 1024 * 1024
    static let backupImageLimit = 2 * 1024 * 1024

    private let archive: Archive
    private var remaining: Int

    /// 명세를 읽어야 ZIP 종류와 전체 한도가 결정된다. 이미 읽은 명세도 총량에 포함한다.
    static func readManifest(_ entry: Entry, from archive: Archive) throws -> Data {
        try extract(entry, from: archive, limit: manifestLimit)
    }

    init(_ archive: Archive, limit: Int, manifestSize: Int) throws {
        guard manifestSize >= 0, manifestSize <= limit else { throw Failure.tooLarge }
        self.archive = archive
        remaining = limit - manifestSize
    }

    /// 한 ZIP의 BIN과 사진은 같은 인스턴스로 읽는다. 압축 해제 전에 남은 용량을 확인한다.
    mutating func read(_ entry: Entry, limit: Int) throws -> Data {
        guard entry.uncompressedSize <= remaining else { throw Failure.tooLarge }
        let data = try Self.extract(entry, from: archive, limit: limit)
        remaining -= data.count
        return data
    }

    mutating func readImage(_ entry: Entry, limit: Int) throws -> Data {
        let data = try read(entry, limit: limit)
        guard Self.isSupportedImage(data) else { throw Failure.invalidPackage }
        return data
    }

    private static func extract(_ entry: Entry, from archive: Archive, limit: Int) throws -> Data {
        // ZIP 헤더의 길이와 실제로 풀린 길이를 둘 다 검사하고 내용의 체크섬도 검증한다.
        guard entry.uncompressedSize > 0, entry.uncompressedSize <= limit else { throw Failure.invalidPackage }
        try Task.checkCancellation()
        let expectedSize = Int(entry.uncompressedSize)
        var data = Data(capacity: expectedSize)
        let checksum = try archive.extract(entry) { chunk in
            guard chunk.count <= expectedSize - data.count else { throw Failure.tooLarge }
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
