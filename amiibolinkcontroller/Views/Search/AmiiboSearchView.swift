import SwiftUI

enum AmiiboSearchScope {
    case favourites, library

    var prompt: LocalizedStringKey {
        self == .favourites ? "즐겨찾기 검색" : "폴더 또는 데이터 검색"
    }
}

struct AmiiboSearchView: View {
    let query: String
    let scope: AmiiboSearchScope
    @Environment(AmiiboLibrary.self) private var library

    var body: some View {
        NavigationStack {
            results
                .navigationDestination(for: AmiiboGame.ID.self) { gameID in
                    if let game = library.games.first(where: { $0.id == gameID }) {
                        GamesDetailView(game: game)
                    }
                }
        }
    }

    private func matchingFolders(for term: String) -> [AmiiboGame] {
        library.games.filter { game in
            term.isEmpty || game.displayName.localizedStandardContains(term)
                || game.alternateTitle?.localizedStandardContains(term) == true
                || game.summary?.localizedStandardContains(term) == true
        }
    }

    @ViewBuilder
    private var results: some View {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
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
