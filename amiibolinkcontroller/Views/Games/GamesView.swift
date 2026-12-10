//
//  GamesView.swift
//  amiibolinkcontroller
//
//  Created by ming on 12/1/26.
//

import SwiftUI

struct GamesView: View {
    @Environment(AmiiboLibrary.self) private var library
    @State private var selectedGameID: AmiiboGame.ID?
    @State private var addingGame = false
    @State private var gameToDelete: AmiiboGame?

    var body: some View {
        GameLibrarySplitView(title: "목록", selection: $selectedGameID) { listSelection in
            List(library.games) { game in
                AmiiboGameRow(game: game, selection: listSelection) { gameToDelete = game }
            }
            .listStyle(.plain)
            .toolbar {
                Button("폴더 생성", systemImage: "plus") {
                    addingGame = true
                }
            }
            .alert("폴더를 삭제할까요?", isPresented: Binding(
                get: { gameToDelete != nil },
                set: { if !$0 { gameToDelete = nil } }
            ), presenting: gameToDelete) { game in
                Button("취소", role: .cancel) {}
                Button("삭제", role: .destructive) {
                    library.deleteGame(game)
                    if !library.games.contains(where: { $0.id == game.id }), selectedGameID == game.id {
                        selectedGameID = nil
                    }
                }
            } message: { game in
                Text("\(game.displayName) 폴더와 이 폴더에만 저장한 데이터 및 태그 파일이 삭제됩니다.")
            }
        } detail: { selection in
            if let game = library.games.first(where: { $0.id == selection }) {
                GamesDetailView(game: game)
                    .id(game.id)
            } else {
                ContentUnavailableView("폴더 선택", systemImage: "folder",
                                       description: Text("폴더를 선택하면 데이터들이 표시됩니다."))
            }
        }
        .sheet(isPresented: $addingGame) { FolderEditorView() }
    }
}

#Preview {
    GamesView()
        .environment(AmiiboLibrary())
        .environment(AmiLoopService())
}
