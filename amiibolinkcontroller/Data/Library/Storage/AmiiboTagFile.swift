import Foundation

enum AmiiboTagFile {
    struct Binary {
        let name: String
        let data: Data
    }

    enum BinaryError: LocalizedError {
        case wrongExtension, empty, tooLarge

        var errorDescription: String? {
            switch self {
            case .wrongExtension: String(localized: "확장자가 .bin인 태그 파일을 선택해 주세요.")
            case .empty: String(localized: "선택한 BIN 파일이 비어 있습니다.")
            case .tooLarge: String(localized: "태그 파일은 64KB 이하여야 합니다.")
            }
        }
    }

    /// 추가·편집 화면에서 고른 개별 BIN을 검사한다. 배포 ZIP의 길이·내부 ID 검사는 CatalogPackage에서 처리한다.
    static func readBinary(from url: URL) throws -> Binary {
        guard url.pathExtension.lowercased() == "bin" else { throw BinaryError.wrongExtension }
        let data = try read(from: url)
        guard !data.isEmpty else { throw BinaryError.empty }
        return Binary(name: url.lastPathComponent, data: data)
    }

    static func read(from url: URL) throws -> Data {
        try LibraryFileReader.read(url, limit: LibraryArchive.binaryLimit, tooLarge: BinaryError.tooLarge)
    }
}
