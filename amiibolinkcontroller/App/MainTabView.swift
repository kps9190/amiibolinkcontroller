import SwiftUI

struct MainTabView: View {
    private enum MainTab {
        case favourites, games, settings, search
    }

    @State private var selectedTab: MainTab
    @State private var tabBeforeSearch: MainTab
    @State private var wideSearch = false
    @State private var query = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(AmiiboLibrary.self) private var library

    init(startupScreen: StartupScreen = .defaultValue) {
        let initialTab: MainTab = startupScreen == .favourites ? .favourites : .games
        _selectedTab = State(initialValue: initialTab)
        _tabBeforeSearch = State(initialValue: initialTab)
    }

    var body: some View {
        let showingSearch = wideSearch && selectedTab == .search
        let widePhone = UIDevice.current.userInterfaceIdiom == .phone && horizontalSizeClass == .regular
        tabs
            .onGeometryChange(for: Bool.self) { window in
                window.activeFold != nil || (widePhone && window.size.width >= 600)
            } action: { wideSearch = $0 }
            .accessibilityHidden(showingSearch)
            .overlay(alignment: .bottom) {
                if wideSearch {
                    ZStack(alignment: .bottom) {
                        // 결과 화면이 사라질 때도 검색창의 하단 기준점을 유지한다.
                        Color.clear
                        if showingSearch {
                            AmiiboSearchView(query: query, scope: searchScope)
                                // 폴더 안에서 검색 범위를 바꿔도 새 결과의 첫 화면으로 돌아간다.
                                .id(searchScope)
                                .padding(.bottom, WideSearchBar.height)
                                .background(Color(uiColor: .systemBackground).ignoresSafeArea())
                                .transition(.opacity)
                        }
                        // 검색 전후에 같은 바를 유지해 키보드가 움직이는 동안에도 폭을 이어서 보간한다.
                        WideSearchBar(
                            query: $query,
                            scope: wideSearchScope,
                            isPresented: showingSearch,
                            showSettings: { tabSelection.wrappedValue = .settings },
                            close: { tabSelection.wrappedValue = tabBeforeSearch }
                        )
                    }
                    .allowsHitTesting(showingSearch)
                    .accessibilityHidden(!showingSearch)
                    .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.36),
                               value: showingSearch)
                }
            }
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

    private var tabs: some View {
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
                if wideSearch {
                    Color.clear
                } else {
                    AmiiboSearchView(query: query, scope: searchScope)
                        .searchable(text: $query, prompt: searchScope.prompt)
                }
            }
            .hidden(selectedTab == .settings)
        }
        .tabViewSearchActivation(.searchTabSelection)
    }

    /// 검색 탭이 활성화된 뒤에도 진입 직전 탭을 기준으로 검색 범위를 유지한다.
    private var searchScope: AmiiboSearchScope {
        let source = selectedTab == .search ? tabBeforeSearch : selectedTab
        return source == .favourites ? .favourites : .library
    }

    /// 검색창과 입력 포커스를 유지한 채 결과와 검색 종료 후 돌아갈 탭만 바꾼다.
    private var wideSearchScope: Binding<AmiiboSearchScope> {
        Binding(get: { searchScope }, set: { scope in
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.28)) {
                tabBeforeSearch = scope == .favourites ? .favourites : .games
            }
        })
    }

    private var tabSelection: Binding<MainTab> {
        // 넓은 화면에서는 빈 검색 탭으로 교체하지 않고 원래 탭 위에 검색을 펼친다.
        Binding(get: {
            wideSearch && selectedTab == .search ? tabBeforeSearch : selectedTab
        }, set: { next in
            if next == .search, selectedTab != .search {
                tabBeforeSearch = selectedTab
                // 넓은 화면의 검색창이 닫히는 동안에는 입력한 문구를 그대로 둔다.
                query = ""
            } else if !wideSearch && next != .search {
                query = ""
            }
            selectedTab = next
        })
    }
}

#Preview {
    MainTabView()
        .environment(AmiLoopService())
        .environment(AmiiboLibrary())
}
