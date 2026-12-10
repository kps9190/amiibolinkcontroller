import Foundation
import SwiftData

@Model
final class CatalogGameRecord {
    var identifier: String
    var position: Int
    var titleEN: String
    var titleKO: String?
    var summaryEN: String?
    var summaryKO: String?

    init(_ game: CatalogManifest.Game, position: Int) {
        identifier = game.id
        self.position = position
        titleEN = game.title.en
        titleKO = game.title.ko
        summaryEN = game.summary?.en
        summaryKO = game.summary?.ko
    }

    func value(korean: Bool) -> AmiiboGame {
        AmiiboGame(id: identifier, title: (korean ? titleKO : nil) ?? titleEN,
                   summary: (korean ? summaryKO : nil) ?? summaryEN,
                   alternateTitle: korean ? titleEN : titleKO)
    }
}

@Model
final class CatalogEntryRecord {
    var identifier: String
    var position: Int
    var gameID: String
    var dataID: String
    var titleEN: String
    var titleKO: String?
    var summaryEN: String?
    var summaryKO: String?

    init(_ entry: CatalogManifest.Entry, item: CatalogManifest.Item, position: Int) {
        identifier = entry.id
        self.position = position
        gameID = entry.gameId
        dataID = item.dataId ?? item.id
        titleEN = item.title.en
        titleKO = item.title.ko
        summaryEN = entry.summary?.en
        summaryKO = entry.summary?.ko
    }

    func value(korean: Bool) -> AmiiboTag {
        AmiiboTag(id: identifier, gameID: gameID, title: (korean ? titleKO : nil) ?? titleEN,
                  subtitle: (korean ? summaryKO : nil) ?? summaryEN ?? "", sharedID: dataID,
                  alternateTitle: korean ? titleEN : titleKO)
    }
}

@Model
final class CatalogBinaryRecord {
    var identifier: String
    var data: Data

    init(identifier: String, data: Data) {
        self.identifier = identifier
        self.data = data
    }
}

@Model
final class CatalogImageRecord {
    var identifier: String
    var isGame: Bool
    @Attribute(.externalStorage) var data: Data

    init(identifier: String, isGame: Bool, data: Data) {
        self.identifier = identifier
        self.isGame = isGame
        self.data = data
    }
}

@Model
final class CatalogRelease {
    var version: Int

    init(version: Int) {
        self.version = version
    }
}
