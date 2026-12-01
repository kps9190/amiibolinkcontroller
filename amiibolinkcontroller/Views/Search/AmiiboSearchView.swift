import SwiftUI

enum AmiiboSearchScope {
    case favourites, library

    var prompt: LocalizedStringKey {
        self == .favourites ? "즐겨찾기 데이터 검색" : "게임 또는 데이터 검색"
    }
}

struct AmiiboSearchView: View {
    let query: String
    let scope: AmiiboSearchScope
    @Environment(AmiiboLibrary.self) private var library

    var body: some View {
        NavigationStack {
            let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if term.isEmpty {
                ContentUnavailableView(scope.prompt, systemImage: "magnifyingglass")
            } else {
                let games = scope == .favourites ? [] : library.games.filter {
                    $0.displayName.localizedStandardContains(term)
                    || $0.alternateTitle?.localizedStandardContains(term) == true
                    || $0.summary?.localizedStandardContains(term) == true
                }
                let candidates = scope == .favourites ? library.favouriteTags : library.tags
                let tags = candidates.filter { $0.matchesSearch(term) }
                if games.isEmpty && tags.isEmpty {
                    ContentUnavailableView.search(text: term)
                } else {
                    List {
                        if !games.isEmpty {
                            Section("게임") {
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
                    .navigationDestination(for: AmiiboGame.ID.self) { gameID in
                        if let game = library.games.first(where: { $0.id == gameID }) {
                            GamesDetailView(game: game)
                        }
                    }
                }
            }
        }
    }
}
