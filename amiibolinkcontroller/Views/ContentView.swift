import SwiftUI

enum StartupScreen: String {
    case favourites, games

    static let preferenceKey = "startupScreen"
    static let defaultValue: Self = .games
}

struct ContentView: View {
    private enum MainTab {
        case favourites, games, settings, search
    }

    @State private var selectedTab: MainTab
    @State private var tabBeforeSearch: MainTab
    @State private var query = ""
    @Environment(AmiiboLibrary.self) private var library

    init(startupScreen: StartupScreen = .defaultValue) {
        let initialTab: MainTab = startupScreen == .favourites ? .favourites : .games
        _selectedTab = State(initialValue: initialTab)
        _tabBeforeSearch = State(initialValue: initialTab)
    }

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("즐겨찾기", systemImage: selectedTab == .favourites ? "star.fill" : "star", value: MainTab.favourites) {
                FavouritesMainView()
            }

            Tab("게임", systemImage: "gamecontroller", value: MainTab.games) {
                GamesView()
            }

            Tab("설정", systemImage: "gearshape", value: MainTab.settings) {
                SettingsView()
            }

            Tab(value: MainTab.search, role: .search) {
                AmiiboSearchView(query: query, scope: searchScope)
                    .searchable(text: $query, prompt: searchScope.prompt)
            }
            .hidden(selectedTab == .settings)
        }
        .tabViewSearchActivation(.searchTabSelection)
        .environment(library)
        .alert("데이터 목록", isPresented: Binding(
            get: { library.errorMessage != nil },
            set: { if !$0 { library.errorMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(library.errorMessage ?? "")
        }
    }

    private var searchScope: AmiiboSearchScope {
        let source = selectedTab == .search ? tabBeforeSearch : selectedTab
        return source == .favourites ? .favourites : .library
    }

    private var tabSelection: Binding<MainTab> {
        Binding(get: { selectedTab }, set: { next in
            if next == .search, selectedTab != .search {
                tabBeforeSearch = selectedTab
            }
            if next != .search { query = "" }
            selectedTab = next
        })
    }
}

#Preview {
    ContentView()
        .environment(AmiLoopService())
        .environment(AmiiboLibrary())
}
