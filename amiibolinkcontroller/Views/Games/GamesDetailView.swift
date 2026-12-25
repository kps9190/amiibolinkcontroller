import SwiftUI

/// 일반 폴더와 즐겨찾기 폴더의 공통 상세 화면이다. favouritesOnly를 조회와 행 동작에 함께 전달한다.
/// 한쪽만 제한하면 즐겨찾기의 휴지통이 실제 데이터를 삭제할 수 있다.
struct GamesDetailView: View {
    let game: AmiiboGame
    var favouritesOnly = false
    @Environment(AmiiboLibrary.self) private var library
    @State private var addingTag = false

    var body: some View {
        let tags = library.tags(in: game, favouritesOnly: favouritesOnly)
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
        .libraryNavigationTitle(Text(game.displayName))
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
