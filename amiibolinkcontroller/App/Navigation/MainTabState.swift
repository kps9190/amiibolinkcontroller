enum MainTab: Hashable {
    case favourites, games, settings, search
}

/// 검색은 현재 탭 위에 열리는 상태다. 검색 중 범위를 바꾸면 닫을 때 돌아갈 탭도 함께 바뀐다.
struct MainTabState {
    private(set) var current: MainTab
    private(set) var isSearching = false
    var query = ""

    init(startupScreen: StartupScreen) {
        current = startupScreen == .favourites ? .favourites : .games
    }

    var scope: AmiiboSearchScope {
        get { current == .favourites ? .favourites : .library }
        set { current = newValue == .favourites ? .favourites : .games }
    }

    func selection(overlay: Bool) -> MainTab {
        isSearching && !overlay ? .search : current
    }

    /// 검색은 출발 탭을 current에 남겨 둔다. 범위만 전환할 때는 이 메서드 대신 scope를 갱신해야
    /// 검색창이 닫히지 않고 기존 검색어로 새 범위를 바로 조회한다.
    mutating func select(_ tab: MainTab, overlay: Bool) {
        if tab == .search {
            guard !isSearching, current != .settings else { return }
            query = ""
            isSearching = true
        } else {
            current = tab
            isSearching = false
            // 닫히는 동안 입력란이 깜빡이지 않도록 오버레이의 검색어는 다음 진입 때 지운다.
            if !overlay { query = "" }
        }
    }
}
