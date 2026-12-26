import Foundation
import SwiftData

/// 배포 레코드와 사용자 레코드는 같은 저장소에 둔다. 배포본 교체 시 사용자 레코드는 건드리지 않는다.
@Model
final class UserFolderRecord {
    var identifier: String
    var position: Int
    var title: String
    var subtitle: String
    var summary: String?
    var alternateTitle: String?

    init(_ game: AmiiboGame, position: Int) {
        identifier = game.id
        self.position = position
        title = game.title
        subtitle = game.subtitle
        summary = game.summary
        alternateTitle = game.alternateTitle
    }

    var game: AmiiboGame {
        AmiiboGame(id: identifier, title: title, subtitle: subtitle,
                   summary: summary, alternateTitle: alternateTitle)
    }
}

/// 직접 추가·복원한 행은 position 순으로 표시한다. 배포 행의 편집본은 원래 순서를 따르고,
/// 이후 업데이트에서 대상 폴더가 사라져도 표시할 수 있도록 편집 당시의 폴더 정보를 남긴다.
@Model
final class UserTagRecord {
    var identifier: String
    var position: Int
    var folderID: String
    var title: String
    var subtitle: String
    var sharedID: String?
    var alternateTitle: String?
    var editedFolderTitle: String?
    var editedFolderSubtitle: String?
    var editedFolderSummary: String?
    var editedFolderAlternateTitle: String?

    init(_ tag: AmiiboTag, position: Int, editedFolder: AmiiboGame? = nil) {
        identifier = tag.id
        self.position = position
        folderID = tag.gameID
        title = tag.title
        subtitle = tag.subtitle
        sharedID = tag.sharedID
        alternateTitle = tag.alternateTitle
        editedFolderTitle = editedFolder?.title
        editedFolderSubtitle = editedFolder?.subtitle
        editedFolderSummary = editedFolder?.summary
        editedFolderAlternateTitle = editedFolder?.alternateTitle
    }

    var tag: AmiiboTag {
        AmiiboTag(id: identifier, gameID: folderID, title: title, subtitle: subtitle,
                  sharedID: sharedID, alternateTitle: alternateTitle)
    }

    var editedFolder: AmiiboGame? {
        guard let editedFolderTitle else { return nil }
        return AmiiboGame(id: folderID, title: editedFolderTitle, subtitle: editedFolderSubtitle ?? "",
                          summary: editedFolderSummary, alternateTitle: editedFolderAlternateTitle)
    }
}

/// BIN과 데이터 사진은 dataID로 공유한다. 폴더 사진은 같은 문자열의 ID가 있어도 별도로 저장한다.
@Model
final class UserAttachmentRecord {
    enum Kind: String { case binary, folderPhoto, tagPhoto }

    var kind: String
    var identifier: String
    @Attribute(.externalStorage) var data: Data

    init(_ kind: Kind, id: String, data: Data) {
        self.kind = kind.rawValue
        identifier = id
        self.data = data
    }
}

/// 즐겨찾기는 사용자가 별을 누른 행의 ID를 유지한다. 삭제 기록은 배포본을 갱신해도 남는다.
@Model
final class UserFlagRecord {
    enum Kind: String { case favourite, deletedFolder, deletedTag }

    var kind: String
    var identifier: String

    init(_ kind: Kind, id: String) {
        self.kind = kind.rawValue
        identifier = id
    }
}

/// 초기화 후에도 유지해, 이전 도중 남은 JSON이 다음 실행에서 되살아나지 않도록 한다.
@Model
final class UserLibraryMigration {
    var verified: Bool

    init(verified: Bool) {
        self.verified = verified
    }
}
