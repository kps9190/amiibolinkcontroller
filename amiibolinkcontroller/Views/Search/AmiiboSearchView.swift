import SwiftUI

enum AmiiboSearchScope {
    case favourites, library

    var prompt: LocalizedStringKey {
        self == .favourites ? "즐겨찾기 검색" : "폴더 또는 데이터 검색"
    }
}

struct AmiiboSearchView: View {
    @Binding var query: String
    let scope: AmiiboSearchScope
    @Environment(AmiiboLibrary.self) private var library

    @State private var selectedFolderID: AmiiboGame.ID?

    var body: some View {
        GeometryReader { geometry in
            if let fold = geometry.activeFold {
                switch scope {
                case .favourites:
                    FlexFavouritesView(division: fold, selection: $selectedFolderID, searchQuery: $query)
                case .library:
                    libraryPanes(division: fold)
                }
            } else {
                NavigationStack {
                    results
                        .navigationDestination(for: AmiiboGame.ID.self) { gameID in
                            if let game = library.games.first(where: { $0.id == gameID }) {
                                GamesDetailView(game: game)
                            }
                        }
                }
                .searchable(text: $query, prompt: scope.prompt)
            }
        }
    }

    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func matchingFolders(for term: String) -> [AmiiboGame] {
        library.games.filter { game in
            term.isEmpty || game.displayName.localizedStandardContains(term)
                || game.alternateTitle?.localizedStandardContains(term) == true
                || game.summary?.localizedStandardContains(term) == true
        }
    }

    private func libraryPanes(division: PaneDivision) -> some View {
        // 폴더 자체가 일치하면 전체 내용을, 데이터만 일치하면 해당 항목만 표시한다.
        let term = self.term
        let folderIDs = Set(matchingFolders(for: term).map(\.id))
        let matches = library.tags.filter { !folderIDs.contains($0.gameID) && $0.matchesSearch(term) }
        let visibleIDs = folderIDs.union(matches.map(\.gameID))
        let folders = library.games.filter { visibleIDs.contains($0.id) }
        let current = folders.first { $0.id == selectedFolderID } ?? folders.first
        let selection = Binding(get: { current?.id }, set: { selectedFolderID = $0 })

        return TwoPaneView(division: division) {
            NavigationStack {
                List(folders) { folder in
                    AmiiboGameRow(game: folder, selection: selection)
                }
                .listStyle(.plain)
                .libraryNavigationTitle(Text("목록"))
            }
        } second: {
            NavigationStack {
                if let current {
                    if folderIDs.contains(current.id) {
                        GamesDetailView(game: current)
                            .id(current.id)
                    } else {
                        List(matches.filter { $0.gameID == current.id }) { tag in
                            AmiiboTagRow(tag: tag)
                        }
                        .listStyle(.plain)
                        .libraryNavigationTitle(Text(current.displayName))
                        .id(current.id)
                    }
                } else if term.isEmpty {
                    ContentUnavailableView("등록된 데이터 없음", systemImage: "tag")
                } else {
                    ContentUnavailableView.search(text: term)
                }
            }
            .searchable(text: $query, prompt: scope.prompt)
        }
    }

    @ViewBuilder
    private var results: some View {
        let term = self.term
        if term.isEmpty {
            ContentUnavailableView(scope.prompt, systemImage: "magnifyingglass")
        } else {
            let games = scope == .favourites ? [] : matchingFolders(for: term)
            let candidates = scope == .favourites ? library.favouriteTags : library.tags
            let tags = candidates.filter { $0.matchesSearch(term) }
            if games.isEmpty && tags.isEmpty {
                ContentUnavailableView.search(text: term)
            } else {
                List {
                    if !games.isEmpty {
                        Section("폴더") {
                            ForEach(games) { game in AmiiboGameRow(game: game) }
                        }
                    }
                    if !tags.isEmpty {
                        Section("데이터") {
                            ForEach(tags) { tag in
                                AmiiboTagRow(tag: tag, showsGame: true, favouritesOnly: scope == .favourites)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }
}
