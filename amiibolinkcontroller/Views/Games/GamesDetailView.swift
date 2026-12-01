import SwiftUI

struct GamesDetailView: View {
    let game: AmiiboGame
    var favouritesOnly = false
    @Environment(AmiiboLibrary.self) private var library
    @State private var addingTag = false

    var body: some View {
        let tags = (favouritesOnly ? library.favouriteTags : library.tags).filter { $0.gameID == game.id }
        List(tags) { tag in
            AmiiboTagRow(tag: tag, favouritesOnly: favouritesOnly)
        }
        .listStyle(.plain)
        .overlay {
            if tags.isEmpty, favouritesOnly {
                ContentUnavailableView("즐겨찾기한 데이터 없음", systemImage: "star")
            } else if tags.isEmpty {
                ContentUnavailableView("등록된 데이터 없음", systemImage: "tag",
                                       description: Text("+ 버튼으로 데이터를 추가할 수 있습니다."))
            }
        }
        .navigationTitle(game.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbar {
            if !favouritesOnly {
                ToolbarItem(placement: .primaryAction) {
                    Button("데이터 추가", systemImage: "plus") {
                        addingTag = true
                    }
                }
            }
        }
        .sheet(isPresented: $addingTag) {
            AmiiboEditorView(target: .new(game))
        }
    }
}
