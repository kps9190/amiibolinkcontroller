import Foundation
import SwiftData

/// SwiftData와 화면용 값 사이의 변환을 담당한다. 저장은 카탈로그와 같은 ModelContext에서 수행한다.
@MainActor
struct UserLibraryStore {
    let context: ModelContext

    enum Change { case rows, favourites, files }

    func load() throws -> LibraryContents {
        var result = LibraryContents()
        let folders = FetchDescriptor<UserFolderRecord>(sortBy: [SortDescriptor(\.position)])
        let tags = FetchDescriptor<UserTagRecord>(sortBy: [SortDescriptor(\.position)])
        result.games = try context.fetch(folders).map(\.game)
        var edits: [String: LibraryContents.EditedTag] = [:]
        for record in try context.fetch(tags) {
            if let folder = record.editedFolder {
                edits[record.identifier] = .init(tag: record.tag, game: folder)
            } else {
                result.tags.append(record.tag)
            }
        }
        result.editedTags = edits
        for record in try context.fetch(FetchDescriptor<UserAttachmentRecord>()) {
            switch UserAttachmentRecord.Kind(rawValue: record.kind) {
            case .binary: result.files[record.identifier] = record.data
            case .folderPhoto: result.setGamePhoto(record.data, for: record.identifier)
            case .tagPhoto: result.setTagPhoto(record.data, for: record.identifier)
            case nil: throw CocoaError(.fileReadCorruptFile)
            }
        }
        var deletedFolders = Set<String>()
        var deletedTags = Set<String>()
        for flag in try context.fetch(FetchDescriptor<UserFlagRecord>()) {
            switch UserFlagRecord.Kind(rawValue: flag.kind) {
            case .favourite: result.favourites.insert(flag.identifier)
            case .deletedFolder: deletedFolders.insert(flag.identifier)
            case .deletedTag: deletedTags.insert(flag.identifier)
            case nil: throw CocoaError(.fileReadCorruptFile)
            }
        }
        result.deletedGameIDs = deletedFolders
        result.deletedTagIDs = deletedTags
        result.normalizeEmptyCollections()
        return result
    }

    /// 별표만 바꾸면 BIN·사진·폴더를 읽거나 쓰지 않는다. 행 변경 시에는 함께 달라진 파일과
    /// 삭제 기록, 다른 행으로 옮겨 간 별표까지 하나의 저장 단위에 포함한다.
    func save(from old: LibraryContents, to next: LibraryContents, change: Change) throws {
        do {
            if change == .rows {
                try syncRows(from: old, to: next)
                try syncFlags(.deletedFolder, old.deletedGameIDs ?? [], next.deletedGameIDs ?? [])
                try syncFlags(.deletedTag, old.deletedTagIDs ?? [], next.deletedTagIDs ?? [])
                try syncFiles(.folderPhoto, old.gamePhotos ?? [:], next.gamePhotos ?? [:])
                try syncFiles(.tagPhoto, old.tagPhotos ?? [:], next.tagPhotos ?? [:])
            }
            if change != .files {
                try syncFlags(.favourite, old.favourites, next.favourites)
            }
            if change != .favourites {
                try syncFiles(.binary, old.files, next.files)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// 명시적 초기화에서만 호출한다. 배포 레코드까지 지운 후 호출자가 한 번만 저장한다.
    func removeAll() throws {
        for row in try context.fetch(FetchDescriptor<UserFolderRecord>()) { context.delete(row) }
        for row in try context.fetch(FetchDescriptor<UserTagRecord>()) { context.delete(row) }
        for row in try context.fetch(FetchDescriptor<UserAttachmentRecord>()) { context.delete(row) }
        for row in try context.fetch(FetchDescriptor<UserFlagRecord>()) { context.delete(row) }
    }

    private func syncFlags(_ kind: UserFlagRecord.Kind, _ old: Set<String>, _ next: Set<String>) throws {
        let removed = old.subtracting(next)
        if !removed.isEmpty {
            let key = kind.rawValue
            let query = FetchDescriptor<UserFlagRecord>(predicate: #Predicate { $0.kind == key })
            for flag in try context.fetch(query) where removed.contains(flag.identifier) {
                context.delete(flag)
            }
        }
        for id in next.subtracting(old) { context.insert(UserFlagRecord(kind, id: id)) }
    }

    private func syncFiles(_ kind: UserAttachmentRecord.Kind, _ old: [String: Data],
                           _ next: [String: Data]) throws {
        guard old != next else { return }
        try sync(old, next, matching: { (row: UserAttachmentRecord) in
            row.kind == kind.rawValue ? row.identifier : nil
        }, make: { UserAttachmentRecord(kind, id: $0, data: $1) })
    }

    private struct Ordered<Value: Equatable>: Equatable {
        let position: Int
        let value: Value
    }

    private func ordered<Value: Identifiable & Equatable>(_ values: [Value]) throws -> [String: Ordered<Value>]
        where Value.ID == String {
        var rows: [String: Ordered<Value>] = [:]
        for (index, value) in values.enumerated() {
            guard rows[value.id] == nil else { throw CocoaError(.fileReadCorruptFile) }
            rows[value.id] = Ordered(position: index, value: value)
        }
        return rows
    }

    private func syncRows(from old: LibraryContents, to next: LibraryContents) throws {
        if old.games != next.games {
            try sync(ordered(old.games), ordered(next.games), matching: { $0.identifier },
                     make: { _, item in UserFolderRecord(item.value, position: item.position) })
        }
        if old.tags != next.tags {
            try sync(ordered(old.tags), ordered(next.tags), matching: { (row: UserTagRecord) in
                row.editedFolderTitle == nil ? row.identifier : nil
            }, make: { _, item in UserTagRecord(item.value, position: item.position) })
        }
        try sync(old.editedTags ?? [:], next.editedTags ?? [:], matching: { (row: UserTagRecord) in
            row.editedFolderTitle != nil ? row.identifier : nil
        }, make: { id, edit in
            guard edit.tag.id == id, edit.tag.gameID == edit.game.id else { throw CocoaError(.fileReadCorruptFile) }
            return UserTagRecord(edit.tag, position: 0, editedFolder: edit.game)
        })
    }

    /// 키가 사라지거나 값이 바뀐 레코드만 교체한다. 새 항목만 추가하면 기존 레코드 조회도 생략한다.
    private func sync<Value: Equatable, Row: PersistentModel>(
        _ old: [String: Value], _ next: [String: Value],
        matching key: (Row) -> String?, make: (String, Value) throws -> Row
    ) throws {
        let removed = Set(old.keys.filter { old[$0] != next[$0] })
        if !removed.isEmpty {
            for row in try context.fetch(FetchDescriptor<Row>()) {
                if let id = key(row), removed.contains(id) { context.delete(row) }
            }
        }
        for (id, value) in next where old[id] != value {
            context.insert(try make(id, value))
        }
    }
}
