import SwiftUI

struct MainTabView: View {
    private enum MainTab {
        case favourites, games, settings, search
    }

    private nonisolated enum SearchLayout: Equatable, Sendable {
        case native, wide, innerPortrait, stacked(PaneDivision)

        var stackedFold: PaneDivision? {
            if case let .stacked(fold) = self { return fold }
            return nil
        }
    }

    @State private var selectedTab: MainTab
    @State private var tabBeforeSearch: MainTab
    @State private var searchLayout = SearchLayout.native
    @State private var hasHinge = false
    @State private var innerScreen = false
    @State private var query = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(AmiiboLibrary.self) private var library

    // 접힌 바깥 화면에서는 분할 영역이 없어도 세로 탭 선택기를 유지한다.
    private var usesTabSelector: Bool { hasHinge || searchLayout != .native }

    init(startupScreen: StartupScreen = .defaultValue) {
        let initialTab: MainTab = startupScreen == .favourites ? .favourites : .games
        _selectedTab = State(initialValue: initialTab)
        _tabBeforeSearch = State(initialValue: initialTab)
    }

    var body: some View {
        let showingSearch = usesTabSelector && selectedTab == .search
        let widePhone = UIDevice.current.userInterfaceIdiom == .phone && horizontalSizeClass == .regular
        let fold = searchLayout.stackedFold
        let dockToKeyboard = fold != nil || searchLayout == .innerPortrait
        tabs
            .background {
                if #available(iOS 27.1, *) {
                    Color.clear.onHingeChange { _, context in
                        let available = context.hinge != nil
                        if hasHinge != available { hasHinge = available }
                        innerScreen = context.hinge.map { $0.status != .closed } ?? false
                    }
                }
                // 키보드가 아래 패널을 가려도 창 전체에서 접힘 선을 계속 추적한다.
                Color.clear
                    .onGeometryChange(for: SearchLayout.self) { window in
                        if let division = window.activeFold {
                            return division.axis == .vertical ? .stacked(division) : .wide
                        }
                        // 접힘 영역이 일시적으로 사라져도 내부 세로 화면에서는 같은 위치를 유지한다.
                        if innerScreen && window.size.height > window.size.width {
                            return .innerPortrait
                        }
                        return widePhone && window.size.width >= 600 ? .wide : .native
                    } action: { searchLayout = $0 }
                    .ignoresSafeArea(.keyboard, edges: .bottom)
            }
            .accessibilityHidden(showingSearch)
            .overlay(alignment: .bottom) {
                if usesTabSelector {
                    ZStack(alignment: .top) {
                        Color.clear
                        if showingSearch {
                            AmiiboSearchView(query: query, scope: searchScope)
                                .id(searchScope)
                                .frame(height: fold?.firstLength)
                                .padding(.bottom, fold == nil ? WideSearchBar.height : 0)
                                .frame(maxHeight: .infinity, alignment: .top)
                                .background(Color(uiColor: .systemBackground).ignoresSafeArea())
                                .transition(.opacity)
                        }
                        // 검색 결과만 상단 패널로 제한하고 검색창과 양쪽 버튼은 항상 아래에 둔다.
                        WideSearchBar(
                            query: $query,
                            scope: selectorScope,
                            isPresented: showingSearch,
                            showSettings: { tabSelection.wrappedValue = .settings },
                            close: { tabSelection.wrappedValue = tabBeforeSearch }
                        )
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .modifier(SearchKeyboardPlacement(
                        enabled: dockToKeyboard,
                        lowerPanelStart: fold.map { $0.firstLength + $0.spacing }
                    ))
                    .allowsHitTesting(showingSearch)
                    .accessibilityHidden(!showingSearch)
                    .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.36),
                               value: showingSearch)
                }
            }
            // 세로 Flex에서 탭 자체가 위쪽 패널 크기로 줄어들지 않도록 전체 높이를 확보한다.
            .ignoresSafeArea(.keyboard, edges: showingSearch && dockToKeyboard ? .bottom : [])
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
                if usesTabSelector {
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
    private var selectorScope: Binding<AmiiboSearchScope> {
        Binding(get: { searchScope }, set: { scope in
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.28)) {
                tabBeforeSearch = scope == .favourites ? .favourites : .games
            }
        })
    }

    private var tabSelection: Binding<MainTab> {
        // 전환 버튼을 사용하는 화면에서는 원래 탭 위에 검색을 펼친다.
        Binding(get: {
            usesTabSelector && selectedTab == .search ? tabBeforeSearch : selectedTab
        }, set: { next in
            if next == .search, selectedTab != .search {
                tabBeforeSearch = selectedTab
                // 검색창이 닫힐 때 문구가 깜빡이지 않도록 다음 검색을 시작할 때 비운다.
                query = ""
            } else if !usesTabSelector && next != .search {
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
