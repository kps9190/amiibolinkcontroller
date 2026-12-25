import Foundation

/// 로컬 JSON과 SwiftData는 같은 트랜잭션에 들어갈 수 없다. 같은 폴더에서 파일 이름을 바꿔
/// 원본을 잠시 보관하고, 카탈로그 버전이 남아 있는지로 중단된 초기화의 진행 단계를 판단한다.
@MainActor
struct LibraryReset {
    let url: URL
    private var staged: URL { url.appendingPathExtension("resetting") }
    private let files = FileManager.default

    func perform(in store: AmiiboCatalogStore) throws {
        try recoverIfNeeded(in: store)
        let hasFile = try isRegularFile(url)
        if hasFile { try files.moveItem(at: url, to: staged) }
        do {
            try store.reset()
        } catch {
            if hasFile { try files.moveItem(at: staged, to: url) }
            throw error
        }
    }

    func recoverIfNeeded(in store: AmiiboCatalogStore) throws {
        guard try isRegularFile(staged) else { return }
        // 설치 버전이 남아 있으면 SwiftData 저장 전에 중단된 경우다.
        // 로컬 데이터만 있던 보관함은 파일 이동 시점에 이미 초기화된 것으로 본다.
        if try store.version > 0 && !isRegularFile(url) {
            try files.moveItem(at: staged, to: url)
        } else {
            try discardStagedFile()
        }
    }

    func discardStagedFile() throws {
        if try isRegularFile(staged) { try files.removeItem(at: staged) }
    }

    // 경로가 디렉터리로 바뀌거나 링크가 생겨도 다른 파일까지 재귀 삭제하지 않는다.
    private func isRegularFile(_ file: URL) throws -> Bool {
        do {
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw CocoaError(.fileWriteUnknown)
            }
            return true
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return false
        }
    }
}
