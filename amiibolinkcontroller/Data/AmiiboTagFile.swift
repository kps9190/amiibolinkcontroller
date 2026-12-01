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

    static func readBinary(from url: URL) throws -> Binary {
        guard url.pathExtension.lowercased() == "bin" else { throw BinaryError.wrongExtension }
        let data = try read(from: url)
        guard !data.isEmpty else { throw BinaryError.empty }
        return Binary(name: url.lastPathComponent, data: data)
    }

    static func read(from url: URL) throws -> Data {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let maxBytes = 64 * 1024
        var data = Data()
        while data.count <= maxBytes {
            guard let chunk = try file.read(upToCount: maxBytes + 1 - data.count),
                  !chunk.isEmpty else { break }
            data.append(chunk)
        }
        guard data.count <= maxBytes else { throw BinaryError.tooLarge }
        return data
    }
}
