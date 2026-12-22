import SwiftUI

struct MainTabView: View {
    private nonisolated enum SearchLayout: Equatable, Sendable {
        case native, wide, innerPortrait
    }

    @State private var navigation: MainTabState
    @State private var searchLayout = SearchLayout.native
    @State private var hasHinge = false
    @State private var innerScreen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(AmiiboLibrary.self) private var library

    // 접힌 바깥 화면에서는 분할 영역이 없어도 세로 탭 선택기를 유지한다.
    private var usesTabSelector: Bool { hasHinge || searchLayout != .native }

    init(startupScreen: StartupScreen = .defaultValue) {
        _navigation = State(initialValue: MainTabState(startupScreen: startupScreen))
    }

    var body: some View {
        let showingSearch = usesTabSelector && navigation.isSearching
        let widePhone = UIDevice.current.userInterfaceIdiom == .phone && horizontalSizeClass == .regular
        let dockToKeyboard = searchLayout == .innerPortrait
        tabs
            .background {
                if #available(iOS 27.1, *) {
                    Color.clear.onHingeChange { _, context in
                        let available = context.hinge != nil
                        if hasHinge != available { hasHinge = available }
                        innerScreen = context.hinge.map { $0.status != .closed } ?? false
                    }
                }
                // 내부 세로 화면에서는 접힘 각도가 달라져도 같은 검색 화면을 유지한다.
                Color.clear
                    .onGeometryChange(for: SearchLayout.self) { window in
                        if let division = window.activeFold {
                            return division.axis == .vertical ? .innerPortrait : .wide
                        }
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
                            AmiiboSearchView(query: navigation.query, scope: navigation.scope)
                                .id(navigation.scope)
                                .padding(.bottom, WideSearchBar.height)
                                .frame(maxHeight: .infinity, alignment: .top)
                                .background(Color(uiColor: .systemBackground).ignoresSafeArea())
                                .transition(.opacity)
                        }
                        WideSearchBar(
                            query: $navigation.query,
                            scope: selectorScope,
                            isPresented: showingSearch,
                            showSettings: { tabSelection.wrappedValue = .settings },
                            close: { tabSelection.wrappedValue = navigation.current }
                        )
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .modifier(SearchKeyboardPlacement(enabled: dockToKeyboard))
                    .allowsHitTesting(showingSearch)
                    .accessibilityHidden(!showingSearch)
                    .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.36),
                               value: showingSearch)
                }
            }
            // 내부 세로 화면은 검색 레이어에서만 키보드 높이를 반영한다.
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
                    AmiiboSearchView(query: navigation.query, scope: navigation.scope)
                        .searchable(text: $navigation.query, prompt: navigation.scope.prompt)
                }
            }
            .hidden(navigation.current == .settings)
        }
        .tabViewSearchActivation(.searchTabSelection)
    }

    private var selectorScope: Binding<AmiiboSearchScope> {
        Binding(get: { navigation.scope }, set: { scope in
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.28)) {
                navigation.scope = scope
            }
        })
    }

    private var tabSelection: Binding<MainTab> {
        Binding(get: { navigation.selection(overlay: usesTabSelector) },
                set: { navigation.select($0, overlay: usesTabSelector) })
    }
}

#Preview {
    MainTabView()
        .environment(AmiLoopService())
        .environment(AmiiboLibrary())
}
