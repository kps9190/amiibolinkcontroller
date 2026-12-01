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
        GameLibrarySplitView(title: "게임", selection: $selectedGameID) {
            List(library.games, selection: $selectedGameID) { game in
                AmiiboGameRow(game: game) { gameToDelete = game }
            }
            .listStyle(.plain)
            .toolbar {
                Button("게임 추가", systemImage: "plus") {
                    title = ""
                    subtitle = ""
                    addingGame = true
                }
            }
            .alert("게임 폴더 추가", isPresented: $addingGame) {
                TextField("게임 이름", text: $title)
                TextField("추가 정보", text: $subtitle)
                Button("취소", role: .cancel) {}
                Button("추가") {
                    library.addGame(title: title.trimmingCharacters(in: .whitespacesAndNewlines), subtitle: subtitle)
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .alert("게임 폴더를 삭제할까요?", isPresented: Binding(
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
                ContentUnavailableView("게임 선택", systemImage: "gamecontroller",
                                       description: Text("게임을 선택하면 데이터 정보가 여기에 표시됩니다."))
            }
        }
    }
}

struct AmiiboGameRow: View {
    let game: AmiiboGame
    var onDelete: (() -> Void)? = nil

    var body: some View {
        NavigationLink(value: game.id) {
            VStack(alignment: .leading, spacing: 4) {
                Text(game.summary == nil ? game.title : game.displayName)
                    .font(.body.weight(.medium))
                if let detail = game.summary ?? (game.subtitle.isEmpty ? nil : game.subtitle) {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(.vertical, 6)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .accessibilityLabel("삭제")
                }
            }
        }
    }
}

#Preview {
    GamesView()
        .environment(AmiiboLibrary())
        .environment(AmiLoopService())
}
