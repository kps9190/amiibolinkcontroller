import SwiftUI

/// 선택한 폴더 ID 하나를 좁은 화면에서는 내비게이션 경로로, 두 패널에서는 상세 화면 입력으로 쓴다.
/// sidebar에 nil을 전달하면 GameFolderLink가 직접 화면 전환을 담당한다.
struct GameLibrarySplitView<Sidebar: View, Detail: View>: View {
    @Environment(\.displayScale) private var displayScale
    let title: LocalizedStringKey
    @Binding var selection: AmiiboGame.ID?
    @ViewBuilder var sidebar: (Binding<AmiiboGame.ID?>?) -> Sidebar
    @ViewBuilder var detail: (AmiiboGame.ID?) -> Detail

    var body: some View {
        GeometryReader { geometry in
            let fold = geometry.activeFold
            if let division = fold ?? PaneDivision.columns(width: geometry.size.width, spacing: 0) {
                TwoPaneView(division: division) {
                    NavigationStack {
                        sidebar($selection)
                            .libraryNavigationTitle(Text(title))
                    }
                    .overlay(alignment: .trailing) {
                        if fold == nil { Color(uiColor: .separator).frame(width: 1 / displayScale) }
                    }
                } second: {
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

struct GameFolderLink<Label: View>: View {
    let id: AmiiboGame.ID
    let selection: Binding<AmiiboGame.ID?>?
    @ViewBuilder var label: () -> Label

    var body: some View {
        folderLink.libraryRowSeparator()
    }

    @ViewBuilder
    private var folderLink: some View {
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
    /// 사진 유무와 상관없이 행의 기본 여백부터 구분선을 그린다.
    func libraryRowSeparator() -> some View {
        listRowSeparator(.visible)
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
    }

    func libraryNavigationTitle(_ title: Text) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.visible, for: .navigationBar)
            .toolbarBackground(Color(uiColor: .systemBackground), for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
    }
}
