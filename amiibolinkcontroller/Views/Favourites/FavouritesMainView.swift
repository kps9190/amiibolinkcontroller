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
        if groupByGame {
            groupedFavourites
        } else {
            flatFavourites
        }
    }

    private var flatFavourites: some View {
        NavigationStack {
            DeviceAndDataView {
                let tags = library.favouriteTags
                List(tags) { tag in
                    AmiiboTagRow(tag: tag, showsGame: true, favouritesOnly: true)
                }
                .listStyle(.plain)
                .overlay {
                    if tags.isEmpty { emptyFavourites }
                }
            }
            .libraryNavigationTitle(Text("즐겨찾기"))
            .toolbar { viewModeControl }
        }
    }

    private var groupedFavourites: some View {
        let gameIDs = Set(library.favouriteTags.map(\.gameID))
        let games = library.games.filter { gameIDs.contains($0.id) }

        return GameLibrarySplitView(title: "즐겨찾기", selection: $selectedGameID) { listSelection in
            List(games) { game in
                GameFolderLink(id: game.id, selection: listSelection) {
                    HStack(spacing: 12) {
                        CatalogThumbnail(data: library.image(for: game), isCover: true)
                        Text(game.displayName)
                    }
                }
            }
            .listStyle(.plain)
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
        .onChange(of: gameIDs) { _, available in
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

#Preview {
    FavouritesMainView()
        .environment(AmiiboLibrary())
        .environment(AmiLoopService())
}
