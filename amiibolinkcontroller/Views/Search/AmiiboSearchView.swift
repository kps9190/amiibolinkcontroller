import SwiftUI

extension AmiiboSearchScope {
    var prompt: LocalizedStringKey {
        self == .favourites ? "즐겨찾기 검색" : "폴더 또는 데이터 검색"
    }
}

/// 두 종류의 검색 UI가 공유하는 결과 화면이다. 검색어와 범위는 상위 탭이 소유하고,
/// 여기서는 현재 보관함에서 다시 조회해 즐겨찾기 해제나 수정 결과를 바로 반영한다.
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
