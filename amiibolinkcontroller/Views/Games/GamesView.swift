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
    @State private var title = ""
    @State private var subtitle = ""

    var body: some View {
        GameLibrarySplitView(title: "목록", selection: $selectedGameID) { listSelection in
            List(library.games, selection: listSelection) { game in
                AmiiboGameRow(game: game) { gameToDelete = game }
            }
            .listStyle(.plain)
            .toolbar {
                Button("폴더 생성", systemImage: "plus") {
                    title = ""
                    subtitle = ""
                    addingGame = true
                }
            }
            .alert("폴더 생성", isPresented: $addingGame) {
                TextField("이름", text: $title)
                TextField("추가 정보", text: $subtitle)
                Button("취소", role: .cancel) {}
                Button("생성") {
                    library.addGame(title: title.trimmingCharacters(in: .whitespacesAndNewlines), subtitle: subtitle)
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
    }
}

#Preview {
    GamesView()
        .environment(AmiiboLibrary())
        .environment(AmiLoopService())
}
