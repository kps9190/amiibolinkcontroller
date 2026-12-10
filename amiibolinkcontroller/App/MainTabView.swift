import SwiftUI

struct MainTabView: View {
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
            Tab(value: MainTab.favourites) {
                FavouritesMainView()
                    .background(MainTabIcons())
            } label: {
                MainTabItem.favourites.label
            }

            Tab(value: MainTab.games) {
                GamesView()
                    .background(MainTabIcons())
            } label: {
                MainTabItem.games.label
            }

            Tab(value: MainTab.settings) {
                SettingsView()
                    .background(MainTabIcons())
            } label: {
                MainTabItem.settings.label
            }

            Tab(value: MainTab.search, role: .search) {
                AmiiboSearchView(query: query, scope: searchScope)
                    .searchable(text: $query, prompt: searchScope.prompt)
            }
            .hidden(selectedTab == .settings)
        }
        .tabViewSearchActivation(.searchTabSelection)
        .environment(library)
        .alert("오류", isPresented: Binding(
            get: { library.errorMessage != nil },
            set: { if !$0 { library.errorMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(library.errorMessage ?? "")
        }
    }

    /// 검색 탭이 활성화된 뒤에도 진입 직전 탭을 기준으로 검색 범위를 유지한다.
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
    MainTabView()
        .environment(AmiLoopService())
        .environment(AmiiboLibrary())
}
