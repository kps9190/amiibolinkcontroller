//
//  FavouritesMainView.swift
//  amiibolinkcontroller
//
//  Created by ming on 12/1/26.
//


import SwiftUI

struct FavouritesMainView: View {
    @Environment(AmiiboLibrary.self) private var library
    @AppStorage("groupFavouriteAmiiboByGame") private var groupByGame = false
    @State private var selectedGameID: AmiiboGame.ID?

    var body: some View {
        GeometryReader { geometry in
            // 접었을 때만 폴더 보기를 강제한다. 펼친 뒤 사용할 사용자의 선택은 바꾸지 않는다.
            if let fold = geometry.activeFold {
                FlexFavouritesView(division: fold, selection: $selectedGameID)
            } else if groupByGame {
                groupedFavourites
            } else {
                flatFavourites
            }
        }
    }

    private var flatFavourites: some View {
        NavigationStack {
            let tags = library.favouriteTags
            List(tags) { tag in
                AmiiboTagRow(tag: tag, showsGame: true, favouritesOnly: true)
            }
            .listStyle(.plain)
            .overlay {
                if tags.isEmpty { emptyFavourites }
            }
            .libraryNavigationTitle(Text("즐겨찾기"))
            .toolbar { viewModeControl }
        }
    }

    private var groupedFavourites: some View {
        let gameIDs = Set(library.favouriteTags.map(\.gameID))
        let games = library.games.filter { gameIDs.contains($0.id) }

        return GameLibrarySplitView(title: "즐겨찾기", selection: $selectedGameID) { listSelection in
            FavouriteFolderList(games: games, selection: listSelection)
                .overlay {
                    if games.isEmpty { emptyFavourites }
                }
                .toolbar { viewModeControl }
        } detail: { selection in
            if let game = games.first(where: { $0.id == selection }) {
                GamesDetailView(game: game, favouritesOnly: true)
                    .id(game.id)
            } else {
                ContentUnavailableView("폴더 선택", systemImage: "folder",
                                       description: Text("폴더를 선택하면 즐겨찾기한 데이터가 표시됩니다."))
            }
        }
        .onChange(of: gameIDs, initial: true) { _, available in
            if let selectedGameID, !available.contains(selectedGameID) {
                self.selectedGameID = nil
            }
        }
    }

    private var emptyFavourites: some View {
        ContentUnavailableView("즐겨찾기 없음", systemImage: "star",
                               description: Text("데이터를 오른쪽으로 밀어 추가하세요."))
    }

    private var viewModeControl: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(groupByGame ? "전체 목록" : "폴더별",
                   systemImage: groupByGame ? "rectangle.grid.1x2" : "list.bullet") {
                groupByGame.toggle()
            }
            .accessibilityValue(groupByGame ? Text("폴더별로 묶기") : Text("전체 목록"))
        }
    }
}

private struct FavouriteFolderList: View {
    @Environment(AmiiboLibrary.self) private var library
    let games: [AmiiboGame]
    let selection: Binding<AmiiboGame.ID?>?

    var body: some View {
        List(games) { game in
            GameFolderLink(id: game.id, selection: selection) {
                HStack(spacing: 12) {
                    CatalogThumbnail(data: library.image(for: game), isCover: true)
                    Text(game.displayName)
                }
            }
        }
        .listStyle(.plain)
    }
}

struct FlexFavouritesView: View {
    @Environment(AmiiboLibrary.self) private var library
    let division: PaneDivision
    @Binding var selection: AmiiboGame.ID?
    var searchQuery: Binding<String>? = nil

    var body: some View {
        let searchTerm = searchQuery?.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let tags = library.favouriteTags.filter { searchTerm.isEmpty || $0.matchesSearch(searchTerm) }
        let gameIDs = Set(tags.map(\.gameID))
        let games = library.games.filter { gameIDs.contains($0.id) }
        // 마지막 즐겨찾기를 해제하면 남은 첫 폴더를 즉시 보여 준다.
        // 자동 선택은 좁은 화면의 내비게이션 경로에 기록하지 않는다.
        let current = games.first { $0.id == selection } ?? games.first
        let activeSelection = Binding<AmiiboGame.ID?>(
            get: { current?.id },
            set: { selection = $0 }
        )

        TwoPaneView(division: division) {
            NavigationStack {
                FavouriteFolderList(games: games, selection: activeSelection)
                    .libraryNavigationTitle(Text("즐겨찾기"))
            }
        } second: {
            let dataPane = NavigationStack {
                if let current {
                    List(tags.filter { $0.gameID == current.id }) { tag in
                        AmiiboTagRow(tag: tag, favouritesOnly: true)
                    }
                    .listStyle(.plain)
                    .libraryNavigationTitle(Text(current.displayName))
                    .id(current.id)
                } else if searchTerm.isEmpty {
                    ContentUnavailableView("등록된 데이터 없음", systemImage: "star")
                } else {
                    ContentUnavailableView.search(text: searchTerm)
                }
            }

            // 두 스택의 공통 부모에 검색을 적용하면 양쪽에 검색창이 생긴다.
            if let searchQuery {
                dataPane.searchable(text: searchQuery, prompt: AmiiboSearchScope.favourites.prompt)
            } else {
                dataPane
            }
        }
    }
}

#Preview {
    FavouritesMainView()
        .environment(AmiiboLibrary())
        .environment(AmiLoopService())
}
