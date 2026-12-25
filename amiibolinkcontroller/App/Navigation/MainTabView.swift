import SwiftUI

/// 탭과 검색 범위는 한 상태에서 관리한다. 접힘 상태가 바뀔 때도 검색어와 선택한 탭을 유지해야 한다.
struct MainTabView: View {
    @State private var navigation: MainTabState
    @State private var wideSearch = false
    @State private var hasHinge = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(AmiiboLibrary.self) private var library

    // 접힌 바깥 화면에서는 분할 영역이 없어도 세로 탭 선택기를 유지한다.
    private var usesTabSelector: Bool { hasHinge || wideSearch }

    init(startupScreen: StartupScreen = .defaultValue) {
        _navigation = State(initialValue: MainTabState(startupScreen: startupScreen))
    }

    var body: some View {
        @Bindable var library = library
        let showingSearch = usesTabSelector && navigation.isSearching
        let widePhone = UIDevice.current.userInterfaceIdiom == .phone && horizontalSizeClass == .regular
        tabs
            .background {
                if #available(iOS 27.1, *) {
                    Color.clear.onHingeChange { _, context in
                        let available = context.hinge != nil
                        if hasHinge != available { hasHinge = available }
                    }
                }
                // 키보드로 줄어든 높이가 검색 방식이나 입력 필드의 수명을 바꾸지 않도록 한다.
                Color.clear
                    .onGeometryChange(for: Bool.self) { window in
                        window.activeFold != nil || (widePhone && window.size.width >= 600)
                    } action: { wideSearch = $0 }
                    .ignoresSafeArea(.keyboard, edges: .bottom)
            }
            .accessibilityHidden(showingSearch)
            // 검색 결과와 하단 바는 같은 키보드 안전 영역을 따른다. Flex에서 펼칠 때도
            // 이전 키보드 프레임을 저장하거나 입력 필드를 다시 만들 필요가 없다.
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
                    .allowsHitTesting(showingSearch)
                    .accessibilityHidden(!showingSearch)
                    .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.36),
                               value: showingSearch)
                }
            }
            .environment(library)
            .alert("오류", isPresented: Binding(presenting: $library.errorMessage)) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(library.errorMessage ?? "")
            }
    }

    private var tabs: some View {
        TabView(selection: tabSelection) {
            Tab(value: MainTab.favourites) {
                FavouritesMainView()
                    .id(library.resetID)
                    .background(MainTabIcons())
            } label: {
                MainTabItem.favourites.label
            }

            Tab(value: MainTab.games) {
                GamesView()
                    .id(library.resetID)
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

    /// 네이티브 검색은 검색 탭을 선택하고, 하단 검색 바를 쓰는 경우에는 출발 탭을 선택한 채 유지한다.
    /// 읽기와 쓰기에 동일한 분기 조건을 전달해야 회전 후 검색 탭이 빈 화면으로 남지 않는다.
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
