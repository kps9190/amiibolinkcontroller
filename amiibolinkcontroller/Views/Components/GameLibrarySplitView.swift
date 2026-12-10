import SwiftUI

struct GameLibrarySplitView<Sidebar: View, Detail: View>: View {
    let title: LocalizedStringKey
    @Binding var selection: AmiiboGame.ID?
    @ViewBuilder var sidebar: (Binding<AmiiboGame.ID?>?) -> Sidebar
    @ViewBuilder var detail: (AmiiboGame.ID?) -> Detail

    var body: some View {
        GeometryReader { geometry in
            if LibraryColumnLayout.usesTwoColumns(width: geometry.size.width) {
                HStack(spacing: 0) {
                    NavigationStack {
                        sidebar($selection)
                            .libraryNavigationTitle(Text(title))
                    }
                    .frame(width: geometry.size.width / 2)
                    Divider()
                    NavigationStack {
                        detail(selection)
                    }
                }
            } else {
                NavigationStack(path: path) {
                    sidebar(nil)
                        .libraryNavigationTitle(Text(title))
                        .navigationDestination(for: AmiiboGame.ID.self) { id in
                            detail(id)
                        }
                }
            }
        }
    }

    private var path: Binding<[AmiiboGame.ID]> {
        // 선택한 폴더를 두 레이아웃이 공유하므로 화면 폭이 바뀌어도 상세 화면이 유지된다.
        // 좁은 화면에서 뒤로 가면 스택 경로가 비고, 그에 맞춰 선택도 해제된다.
        Binding(
            get: { selection.map { [$0] } ?? [] },
            set: { selection = $0.last }
        )
    }
}

enum LibraryColumnLayout {
    // 펼친 Duo는 세로에서도 두 칸을 쓸 수 있다. 방향이나 기기 이름 대신 실제 영역의 너비를 기준으로 한다.
    static func usesTwoColumns(width: CGFloat) -> Bool { width >= 600 }
}

struct GameFolderLink<Label: View>: View {
    let id: AmiiboGame.ID
    let selection: Binding<AmiiboGame.ID?>?
    @ViewBuilder var label: () -> Label

    var body: some View {
        if let selection {
            Button {
                selection.wrappedValue = id
            } label: {
                label()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selection.wrappedValue == id ? .isSelected : [])
            .listRowBackground(selection.wrappedValue == id ? Color.accentColor.opacity(0.12) : nil)
        } else {
            NavigationLink(value: id, label: label)
        }
    }
}

extension View {
    func libraryNavigationTitle(_ title: Text) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.visible, for: .navigationBar)
            .toolbarBackground(Color(uiColor: .systemBackground), for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
    }
}
