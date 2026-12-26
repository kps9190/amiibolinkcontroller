import Foundation
import SwiftData

struct AmiiboCatalog {
    let games: [AmiiboGame]
    let tags: [AmiiboTag]
    var binaries: [String: Data] = [:]
    var gameImages: [String: Data] = [:]
    var itemImages: [String: Data] = [:]

    static let empty = Self(games: [], tags: [])
}

@MainActor
final class AmiiboCatalogStore {
    enum Failure: LocalizedError {
        case invalid
        case alreadyCurrent

        var errorDescription: String? {
            switch self {
            case .invalid: String(localized: "카탈로그 JSON 형식이 올바르지 않습니다.")
            case .alreadyCurrent: String(localized: "현재 카탈로그와 같거나 이전 버전입니다.")
            }
        }
    }

    private let container: ModelContainer
    private let context: ModelContext

    var userLibrary: UserLibraryStore { UserLibraryStore(context: context) }

    init(inMemory: Bool = false, url: URL? = nil) throws {
        let schema = Schema([CatalogGameRecord.self, CatalogEntryRecord.self, CatalogBinaryRecord.self,
                             CatalogImageRecord.self, CatalogRelease.self,
                             UserFolderRecord.self, UserTagRecord.self, UserAttachmentRecord.self,
                             UserFlagRecord.self, UserLibraryMigration.self])
        // 기존 저장소 이름과 배포 모델을 그대로 유지하고 사용자 모델만 추가한다.
        let configuration: ModelConfiguration
        if let url {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration("AmiiboCatalog", schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration("AmiiboCatalog", schema: schema, isStoredInMemoryOnly: inMemory,
                                               cloudKitDatabase: .none)
        }
        let container = try ModelContainer(for: schema, configurations: [configuration])
        self.container = container
        context = ModelContext(container)
        // 검증된 카탈로그 전체와 버전 번호를 한 번에 반영할 때만 저장한다.
        context.autosaveEnabled = false
    }

    var version: Int {
        get throws {
            try context.fetch(FetchDescriptor<CatalogRelease>()).first?.version ?? 0
        }
    }

    /// 설치와 초기화가 같은 레코드 목록을 사용한다. 버전도 함께 지워야 이전 ZIP을 다시 설치할 수 있다.
    private func removeCatalogRecords() throws {
        try context.fetch(FetchDescriptor<CatalogEntryRecord>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<CatalogGameRecord>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<CatalogBinaryRecord>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<CatalogImageRecord>()).forEach { context.delete($0) }
        try context.fetch(FetchDescriptor<CatalogRelease>()).forEach { context.delete($0) }
    }

    func reset() throws {
        do {
            try removeCatalogRecords()
            // 명시적 초기화만 사용자 변경분도 지운다. 이전 완료 상태는 유지한다.
            try userLibrary.removeAll()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func install(_ package: CatalogPackage) throws {
        try install(package.manifest, binaries: package.binaries,
                    gameImages: package.gameImages, itemImages: package.itemImages)
    }

    /// 교체 전에 ID 중복과 모든 참조를 확인한다. BIN·사진 파일명은 item.id로 검사하고,
    /// 화면에서 조회할 때는 item.dataId가 있으면 그 값을 쓴다. 두 키가 항상 같다고 가정하면 안 된다.
    func install(_ data: Data, binaries: [String: Data] = [:],
                 gameImages: [String: Data] = [:], itemImages: [String: Data] = [:]) throws {
        guard let manifest = try? JSONDecoder().decode(CatalogManifest.self, from: data),
              manifest.schemaVersion == 1, manifest.catalogVersion > 0, !manifest.games.isEmpty else {
            throw Failure.invalid
        }
        guard manifest.catalogVersion > (try version) else { throw Failure.alreadyCurrent }

        let games = Set(manifest.games.map(\.id))
        let entryIDs = Set(manifest.entries.map(\.id))
        let itemIDs = Set(manifest.items.map(\.id))
        let dataIDs = Set(manifest.items.map { $0.dataId ?? $0.id })
        guard games.count == manifest.games.count, !games.contains(""),
              entryIDs.count == manifest.entries.count, !entryIDs.contains(""),
              itemIDs.count == manifest.items.count, !itemIDs.contains(""),
              dataIDs.count == manifest.items.count, !dataIDs.contains(""),
              gameImages.keys.allSatisfy(games.contains), itemImages.keys.allSatisfy(itemIDs.contains),
              binaries.keys.allSatisfy(itemIDs.contains),
              manifest.entries.allSatisfy({ games.contains($0.gameId) && itemIDs.contains($0.itemId) }) else {
            throw Failure.invalid
        }
        let items = Dictionary(uniqueKeysWithValues: manifest.items.map { ($0.id, $0) })

        do {
            // 새 카탈로그가 유효한지 확인한 뒤 기존 항목을 교체한다. 저장에 실패하면 이전 버전으로 되돌린다.
            try removeCatalogRecords()
            for (position, game) in manifest.games.enumerated() {
                context.insert(CatalogGameRecord(game, position: position))
                if let image = gameImages[game.id] {
                    context.insert(CatalogImageRecord(identifier: game.id, isGame: true, data: image))
                }
            }
            for (position, entry) in manifest.entries.enumerated() {
                guard let item = items[entry.itemId] else { throw Failure.invalid }
                context.insert(CatalogEntryRecord(entry, item: item, position: position))
            }
            for item in manifest.items {
                if let binary = binaries[item.id] {
                    context.insert(CatalogBinaryRecord(identifier: item.dataId ?? item.id, data: binary))
                }
                if let image = itemImages[item.id] {
                    context.insert(CatalogImageRecord(identifier: item.dataId ?? item.id, isGame: false, data: image))
                }
            }
            context.insert(CatalogRelease(version: manifest.catalogVersion))
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// SwiftData 모델을 화면에 직접 전달하지 않고 언어와 정렬 순서를 적용한 값으로 변환한다.
    /// 이미지와 BIN은 행마다 복사하지 않고 공유 키별로 조회한다.
    func load(korean: Bool) throws -> AmiiboCatalog {
        // 데이터베이스의 삽입 순서에 의존하지 않고 배포 파일에 정의된 폴더와 항목 순서를 복원한다.
        let gameRows = try context.fetch(FetchDescriptor<CatalogGameRecord>(sortBy: [SortDescriptor(\.position)]))
        let tagRows = try context.fetch(FetchDescriptor<CatalogEntryRecord>(sortBy: [SortDescriptor(\.position)]))
        let files = try context.fetch(FetchDescriptor<CatalogBinaryRecord>())
        let images = try context.fetch(FetchDescriptor<CatalogImageRecord>())
        var gameImages: [String: Data] = [:]
        var itemImages: [String: Data] = [:]
        for image in images {
            if image.isGame { gameImages[image.identifier] = image.data }
            else { itemImages[image.identifier] = image.data }
        }
        return AmiiboCatalog(games: gameRows.map { $0.value(korean: korean) },
                             tags: tagRows.map { $0.value(korean: korean) },
                             binaries: Dictionary(uniqueKeysWithValues: files.map { ($0.identifier, $0.data) }),
                             gameImages: gameImages, itemImages: itemImages)
    }
}
