import Foundation
import Testing
@testable import amiibolinkcontroller

@MainActor
struct SearchTests {
    @Test(arguments: [true, false])
    func tabSelectionPreservesQueryUntilNextSearch(overlay: Bool) {
        var state = MainTabState(startupScreen: .favourites)
        state.select(.search, overlay: overlay)
        #expect(state.selection(overlay: overlay) == (overlay ? .favourites : .search))
        #expect(state.scope == .favourites)
        state.query = "Link"
        state.scope = .library
        #expect(state.query == "Link")
        state.select(state.current, overlay: overlay)
        #expect(state.selection(overlay: overlay) == .games)
        state.select(.search, overlay: overlay)
        #expect(state.query.isEmpty)
        state.select(.settings, overlay: overlay)
        state.select(.search, overlay: overlay)
        #expect(!state.isSearching)
        #expect(state.current == .settings)
    }

    @Test func searchIgnoresDescriptionsAndFolderDetails() throws {
        let library = AmiiboLibrary()
        try #require(library.addGame(title: "젤다", subtitle: "보코블린 장비"))
        let game = try #require(library.games.first)
        try #require(library.addTag(to: game, title: "가디언", subtitle: "용골 보코블린 장비", data: Data([1])))
        try #require(library.addTag(to: game, title: "보코블린", subtitle: "", data: Data([2])))
        for tag in library.tags { library.toggleFavourite(tag) }

        let results = library.search("보코", in: .library)
        #expect(results.games.isEmpty)
        #expect(results.tags.map(\.title) == ["보코블린"])
        #expect(library.search("보코", in: .favourites).tags.map(\.title) == ["보코블린"])
        #expect(library.search("가디", in: .library).tags.first?.subtitle == "용골 보코블린 장비")
        let folderResults = library.search("젤다", in: .library)
        #expect(folderResults.games == [game])
        #expect(folderResults.tags.isEmpty)
    }

    @Test func catalogueSearchIncludesBothNamesButNotSummaries() {
        let folder = AmiiboGame(id: "game", title: "젤다", summary: "보코블린 장비", alternateTitle: "Zelda")
        let tag = AmiiboTag(id: "tag", gameID: folder.id, title: "Guardian",
                            subtitle: "Dragonbone Boko equipment", alternateTitle: "가디언")
        #expect(folder.matchesSearch("젤다"))
        #expect(folder.matchesSearch("zelda"))
        #expect(!folder.matchesSearch("보코"))
        #expect(tag.matchesSearch("guard"))
        #expect(tag.matchesSearch("가디"))
        #expect(!tag.matchesSearch("Boko"))
    }

    @Test func favouritesOnlySearchesSelectedRows() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = try CatalogFixture.library(url: directory.appending(path: "data.json"))
        let tag = try #require(library.tags.first { $0.id == "totk-ocarina-link" })
        library.toggleFavourite(tag)
        let query = "  Ocarina\n"
        let matches = library.search(query, in: .favourites)
        #expect(matches.term == "Ocarina")
        #expect(matches.games.isEmpty)
        #expect(matches.tags.map(\.id) == [tag.id])
        #expect(library.favouriteGame(id: tag.gameID)?.id == tag.gameID)
        #expect(library.favouriteGame(id: "zelda-botw") == nil)
        #expect(library.search(query, in: .library).tags.count > 1)
        #expect(!library.search("Zelda", in: .library).games.isEmpty)
        #expect(library.search("Zelda", in: .favourites).games.isEmpty)
        #expect(library.search(" \n ", in: .library).isEmpty)
        library.toggleFavourite(tag)
        #expect(library.search(query, in: .favourites).isEmpty)
        #expect(library.favouriteGame(id: tag.gameID) == nil)
    }

    @Test func selectedTagsFollowLibraryOrderAndIgnoreUnknownRows() {
        var contents = LibraryContents()
        contents.tags = (0..<8).map { AmiiboTag(id: String($0), gameID: "folder", title: "Entry") }
        let index = LibraryIndex(catalog: .empty, local: contents)
        #expect(index.selectedTags(["7", "1", "missing"]).map(\.id) == ["1", "7"])
        #expect(index.selectedTags(["6", "4", "1", "7", "5"]).map(\.id) == ["1", "4", "5", "6", "7"])
        #expect(index.tag(id: "missing") == nil)
        #expect(index.tag(id: "4")?.id == "4")
    }
}
