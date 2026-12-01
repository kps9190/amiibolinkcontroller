import SwiftUI

struct GameLibrarySplitView<Sidebar: View, Detail: View>: View {
    let title: LocalizedStringKey
    @Binding var selection: AmiiboGame.ID?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ViewBuilder var sidebar: () -> Sidebar
    @ViewBuilder var detail: (AmiiboGame.ID?) -> Detail

    var body: some View {
        if horizontalSizeClass == .regular {
            GeometryReader { geometry in
                let columnWidth = max(240, geometry.size.width / 2)
                NavigationSplitView {
                    sidebar()
                        .libraryNavigationTitle(title)
                        .navigationSplitViewColumnWidth(min: 240, ideal: columnWidth, max: columnWidth)
                } detail: {
                    detail(selection)
                }
                .navigationSplitViewStyle(.balanced)
            }
        } else {
            NavigationStack(path: path) {
                sidebar()
                    .libraryNavigationTitle(title)
                    .navigationDestination(for: AmiiboGame.ID.self) { id in
                        detail(id)
                    }
            }
        }
    }

    private var path: Binding<[AmiiboGame.ID]> {
        Binding(
            get: { selection.map { [$0] } ?? [] },
            set: { selection = $0.last }
        )
    }
}

extension View {
    func libraryNavigationTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.visible, for: .navigationBar)
    }
}
