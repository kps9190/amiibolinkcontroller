import Foundation

/// 파일 앱에서 선택한 BIN과 ZIP의 공통 읽기 경로. 외부 파일에 대한 접근 권한은 읽는 동안만 유지한다.
nonisolated enum LibraryFileReader {
    static func read(_ url: URL, limit: Int, tooLarge: any Error) throws -> Data {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }

        // 공급자가 알려 준 파일 크기에 의존하지 않는다. 경계에서 한 바이트 더 읽어 초과를 판별한다.
        var data = Data()
        while true {
            try Task.checkCancellation()
            let remaining = limit - data.count
            let count = min(64 * 1024, remaining + 1)
            guard let chunk = try file.read(upToCount: count), !chunk.isEmpty else { return data }
            guard chunk.count <= remaining else { throw tooLarge }
            data.append(chunk)
        }
    }
}
