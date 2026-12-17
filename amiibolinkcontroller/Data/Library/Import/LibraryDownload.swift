import Foundation
import Synchronization

/// 원격 다운로드의 용량 제한과 HTTP 검증을 담당한다. 내려받은 파일은 로컬 ZIP과 같은 절차로 읽는다.
extension LibraryImport {
    static func download(from address: String, session: URLSession = .shared) async throws -> Self {
        let url = try CatalogPackage.downloadURL(from: address)
        let request = URLRequest(url: url, timeoutInterval: 30)
        let limit = DownloadLimit()
        let (file, response): (URL, URLResponse)
        do {
            (file, response) = try await session.download(for: request, delegate: limit)
        } catch {
            if limit.wasExceeded { throw CatalogPackage.Failure.tooLarge }
            throw error
        }
        defer { try? FileManager.default.removeItem(at: file) }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.url?.scheme?.lowercased() == "https" else { throw CatalogPackage.Failure.downloadFailed }
        guard http.expectedContentLength <= Int64(CatalogPackage.maximumSize) else { throw CatalogPackage.Failure.tooLarge }
        return try await readFile(file)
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
