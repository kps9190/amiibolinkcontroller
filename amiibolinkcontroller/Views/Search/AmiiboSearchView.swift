import SwiftUI

extension AmiiboSearchScope {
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
                    if let game = library.game(id: gameID) {
                        GamesDetailView(game: game)
                    }
                }
        }
    }

    @ViewBuilder
    private var results: some View {
        let matches = library.search(query, in: scope)
        if matches.term.isEmpty {
            ContentUnavailableView(scope.prompt, systemImage: "magnifyingglass")
        } else if matches.isEmpty {
            ContentUnavailableView.search(text: matches.term)
        } else {
            List {
                if !matches.games.isEmpty {
                    Section("폴더") {
                        ForEach(matches.games) { game in AmiiboGameRow(game: game) }
                    }
                }
                if !matches.tags.isEmpty {
                    Section("데이터") {
                        ForEach(matches.tags) { tag in
                            AmiiboTagRow(tag: tag, showsGame: true, favouritesOnly: scope == .favourites)
                        }
                    }
                }
            }
            .listStyle(.plain)
        }
    }
}
