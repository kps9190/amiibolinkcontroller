import Foundation
import SwiftData

/// 기존 버전의 JSON과 초기화 도중 남은 임시 파일만 다룬다. 새 변경은 SwiftData에만 저장한다.
@MainActor
struct LegacyLibrary {
    let url: URL
    private var staged: URL { url.appendingPathExtension("resetting") }
    private let files = FileManager.default

    /// JSON을 읽고 사용자 레코드와 이전 상태를 함께 커밋한다. 검증 전 종료된 경우에는
    /// 이미 저장한 레코드를 다시 삽입하지 않고 다음 실행에서 원본 대조부터 재개한다.
    func migrate(into store: UserLibraryStore, catalogVersion: Int) throws -> LibraryContents {
        let context = store.context
        let state = try context.fetch(FetchDescriptor<UserLibraryMigration>()).first
        if state?.verified == true {
            let contents = try store.load()
            // 완료 표시를 저장한 직후 종료됐다면 동일한 원본만 정리한다.
            // 나중에 같은 경로에 나타난 다른 파일은 가져오거나 삭제하지 않는다.
            if let leftover = try? read(catalogVersion: catalogVersion), leftover == contents {
                try removeFiles()
            }
            return contents
        }

        let source = try read(catalogVersion: catalogVersion)
        let migration: UserLibraryMigration
        if let state {
            migration = state
        } else {
            migration = UserLibraryMigration(verified: source == nil)
            context.insert(migration)
            try store.save(from: LibraryContents(), to: source ?? LibraryContents(), change: .rows)
        }
        // 다른 컨텍스트로 다시 읽어 메모리에 남은 객체가 아닌 저장된 BIN과 사진까지 대조한다.
        let verifier = ModelContext(context.container)
        verifier.autosaveEnabled = false
        let saved = try UserLibraryStore(context: verifier).load()
        guard let source else {
            guard state == nil else { throw CocoaError(.fileReadCorruptFile) }
            try removeFiles()
            return saved
        }
        guard saved == source else { throw CocoaError(.fileReadCorruptFile) }
        migration.verified = true
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        try removeFiles()
        return saved
    }

    /// 과거 초기화에서 카탈로그 삭제가 커밋되기 전이라면 임시 파일이 원본이다.
    /// 버전이 사라진 경우 이미 확정된 삭제를 되돌리지 않는다.
    private func read(catalogVersion: Int) throws -> LibraryContents? {
        let source: URL
        if try isRegularFile(url) {
            source = url
        } else if catalogVersion > 0, try isRegularFile(staged) {
            source = staged
        } else {
            return nil
        }
        var contents = try JSONDecoder().decode(LibraryContents.self, from: Data(contentsOf: source))
        contents.normalizeEmptyCollections()
        return contents
    }

    private func removeFiles() throws {
        for file in [url, staged] where try isRegularFile(file) {
            try files.removeItem(at: file)
        }
    }

    // 파일이 디렉터리나 링크로 바뀌었으면 다른 데이터를 건드리지 않고 중단한다.
    private func isRegularFile(_ file: URL) throws -> Bool {
        do {
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw CocoaError(.fileReadUnknown)
            }
            return true
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return false
        }
    }
}
