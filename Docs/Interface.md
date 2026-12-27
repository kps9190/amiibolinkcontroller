# 화면 상태와 전환

[인수인계](Handover.md) · [보관함](Library.md) · [Bluetooth](Bluetooth.md) · [검증 절차](Maintenance.md)

## 앱을 열고 목록에 들어가기까지

[앱 진입점](../amiibolinkcontroller/App/amiibolinkcontrollerApp.swift)이 `AmiLoopService`와 `AmiiboLibrary`를 생성합니다. 새 화면을 단독으로 미리 볼 때도 해당 화면이 읽는 환경 객체를 넣어야 합니다. 예를 들어 데이터 행이 있는 화면은 두 객체를 모두 사용합니다. 미리보기와 시험에서 파일을 쓴다면 임시 URL을 지정합니다.

| 단계 | 코드에서 볼 곳 | 상태가 바뀌는 조건 |
| --- | --- | --- |
| 스플래시 | [AppEntryView](../amiibolinkcontroller/App/Launch/AppEntryView.swift)의 `showingSplash` | 완료 전이며 동작 줄이기가 꺼져 있을 때 표시합니다. |
| 화면 합류 | [DeviceTransferSplash](../amiibolinkcontroller/App/Launch/DeviceTransferSplash.swift)의 `arrivalFrame` | 연출 2.45초 뒤 `arrival`을 0.46초 동안 변경해 연결 화면의 그림 위치에 맞춥니다. |
| 기기 선택 | [ConnectionView](../amiibolinkcontroller/Views/Connection/ConnectionView.swift) | 연결 시트가 닫히면 준비 상태에 따라 ‘계속’ 또는 ‘연결하지 않고 앱으로’를 표시합니다. |
| 탭 진입 | `openMainScreen()` → [MainTabView](../amiibolinkcontroller/App/Navigation/MainTabView.swift) | `enteredApp`이 참이 되면 시작 탭을 정합니다. 진입한 뒤 기기가 끊겨도 첫 화면으로 보내지 않습니다. |

**그림이 두 번 보이거나 위치가 튈 때** — `ConnectionDeviceFrame`은 실제 그림의 앵커를 부모에 전달합니다. 스플래시가 표시되는 동안 연결 화면은 레이아웃 계산에 참여하며 터치와 접근성 노출은 막혀 있습니다. 조건문으로 연결 화면까지 없애면 도착 지점을 얻을 수 없습니다. 가로로 길고 높이가 520pt 미만인 일반 창에서는 기기와 조작부가 좌우에 놓입니다. 활성 접힘 영역이 있으면 먼저 두 패널로 나뉩니다.

**회전 색상이 바뀌는 각도** — [DeviceTurntable](../amiibolinkcontroller/Views/Connection/DeviceTurntable.swift)은 한 바퀴 4.8초를 96프레임으로 나눕니다. 색상과 프레임을 같은 경과 시간으로 계산해 72번 옆면 전후로 색상을 섞습니다. [TurntableFrames](../amiibolinkcontroller/Views/Connection/TurntableFrames.swift)는 black·pattern·mask 세 묶음과 원본의 잘린 영역 비율, 디코딩 이미지 캐시를 관리합니다. 렌더를 교체하면 `crop`, `frameCount`, `sideProfileFrame`과 [프레임 테스트](../amiibolinkcontrollerTests/Interface/TurntableFramesTests.swift)를 함께 확인합니다.

## 상태 소유자

| 값 | 소유자와 수명 | 수정 시 주의점 |
| --- | --- | --- |
| `startupScreen` | [StartupScreen](../amiibolinkcontroller/App/Navigation/StartupScreen.swift)과 AppStorage | 저장값은 `games`, `favourites`입니다. ‘목록’ 표시명과 저장값을 구별합니다. |
| `current`, `isSearching`, `query` | [MainTabState](../amiibolinkcontroller/App/Navigation/MainTabState.swift), 현재 탭 화면 | `scope`는 `current`에서 파생됩니다. 별도 검색 범위를 추가로 저장하면 복귀 탭이 어긋납니다. |
| `selectedGameID` | [목록](../amiibolinkcontroller/Views/Games/GamesView.swift)과 [즐겨찾기](../amiibolinkcontroller/Views/Favourites/FavouritesMainView.swift)가 각각 소유 | 동일한 폴더 ID로 경로와 상세 화면을 연결합니다. 자동으로 표시한 첫 폴더를 선택 기록으로 쓰지 않습니다. |
| `groupFavouriteAmiiboByGame` | 즐겨찾기 AppStorage | Flex에서는 폴더별 화면을 강제로 보여 주되 사용자의 선택값은 유지합니다. |
| `focused` | [WideSearchBar](../amiibolinkcontroller/Views/Search/WideSearchBar.swift) | 입력 포커스를 잃어도 검색 결과가 남을 수 있습니다. `isPresented` 변화에서 포커스를 조정합니다. |
| 알림 본문과 표시 | 해당 화면의 옵셔널 값 | [Binding(presenting:)](../amiibolinkcontroller/Views/Components/AlertBinding.swift)은 알림을 닫을 때 값을 비웁니다. 열 때는 본문 값을 먼저 설정합니다. |

## 검색 동작 추적

1. `MainTabView.tabSelection`이 `MainTabState.select`에 선택 이벤트를 전달합니다. 설정에서는 검색 탭을 숨기고 상태에서도 검색 진입을 차단합니다.
2. 일반 창에서는 `Tab(role: .search)` 안의 `.searchable`을 사용합니다. `usesTabSelector`가 참이면 현재 탭 위에 검색 결과와 조작부를 한 번만 올립니다. 이때 네이티브 검색 탭의 내용은 비웁니다.
3. `usesTabSelector = hasHinge || wideSearch`입니다. `hasHinge`는 경첩 존재 여부이고 `wideSearch`는 활성 접힘 영역이 있거나 가로 크기 클래스가 regular인 전화기에서 폭이 600pt 이상일 때 참입니다. 넓은 iPad와 펼친 전화기가 항상 같은 검색 방식을 쓰는 것은 아닙니다.
4. [AmiiboSearchView](../amiibolinkcontroller/Views/Search/AmiiboSearchView.swift)가 [LibrarySearch](../amiibolinkcontroller/Data/Library/Models/LibrarySearch.swift)를 호출합니다. 앞뒤 공백을 제거한 검색어가 비면 안내를, 결과가 없으면 빈 결과를 표시합니다. 목록에서는 폴더와 태그를 각각 이름으로 찾고, 즐겨찾기에서는 별표를 붙인 태그만 찾습니다. [검색 조건](../amiibolinkcontroller/Data/Library/Models/LibraryEntries.swift)은 `title`과 다른 언어 이름인 `alternateTitle`만 비교합니다. `subtitle`과 `summary`는 결과에 표시하되 검색에서는 제외합니다.
5. [SearchTabSelector](../amiibolinkcontroller/Views/Search/SearchTabSelector.swift)는 0.3초 길게 누르기와 드래그를 순차 처리합니다. 시작점 근처 5pt 이내의 작은 움직임은 무시합니다. 손을 떼는 시점의 유효한 위치에서만 탭을 확정합니다. 짧은 탭은 메뉴를 열지 않습니다.

| 사용자 동작 | `current` | 검색 중 | 검색어 |
| --- | --- | --- | --- |
| 목록에서 검색 시작 | games | 예 | 빈 값 |
| 글자 입력 후 별로 범위 변경 | favourites | 예 | 유지 |
| 오버레이 닫기 | favourites | 아니요 | 닫힘 애니메이션 동안 유지 |
| 다시 검색 | favourites | 예 | 새로 비움 |
| 검색 중 설정 선택 | settings | 아니요 | 다음 검색에 전달되지 않음 |

**회전 후 검색창이 가려지면** `hasHinge`, `wideSearch`, `navigation.isSearching`, `focused` 순으로 확인합니다. 검색 방식 판정용 배경은 키보드로 인한 크기 변화를 무시하고, 검색창과 결과는 같은 키보드 안전 영역을 따릅니다. 검색 바에 키보드 높이를 한 번 더 빼거나 이전 프레임을 저장하면 펼칠 때 여백이 남을 수 있습니다. 하단 바의 접근성 식별자는 `search.query`이며 네이티브 검색은 `app.searchFields`로 찾습니다.

## 폴더와 설정 레이아웃

[PaneDivision](../amiibolinkcontroller/Views/Layout/PaneDivision.swift)은 접힘 영역과 현재 뷰의 교집합을 계산합니다. 긴 세로 경첩은 좌우 배치, 가로 경첩은 상하 배치입니다. 두 영역 중 하나의 길이가 0 이하면 분할하지 않습니다. 일반 창에서 `columns`는 폭 600pt 이상일 때 패널 간격을 뺀 나머지를 반씩 나눕니다.

- [GameLibrarySplitView](../amiibolinkcontroller/Views/Layout/GameLibrarySplitView.swift)는 일반 두 열 간격을 0으로 두고 구분선을 그립니다. 좁은 창에서는 선택 ID 하나를 `NavigationStack` 경로로 투영합니다. 뒤로 가서 경로가 비면 선택도 해제됩니다.
- [GamesDetailView](../amiibolinkcontroller/Views/Games/GamesDetailView.swift)의 `favouritesOnly`는 목록 필터, 추가 버튼 노출, 휴지통의 의미를 함께 제어합니다. 검색 결과도 같은 플래그를 전달해야 합니다.
- [SettingsView](../amiibolinkcontroller/Views/Settings/SettingsView.swift)는 일반 두 열 간격으로 28pt를 씁니다. 미연결 시 첫 패널 중앙에 연결 버튼을 고정합니다. 연결 시 기기 정보만 필요에 따라 스크롤하고 해제 버튼은 아래에 둡니다. 두 번째 패널은 자체 목록으로 스크롤됩니다.
- [MainTabIcons](../amiibolinkcontroller/App/Navigation/MainTabIcons.swift)는 UIKit 탭 항목의 기본·선택 이미지를 구성합니다. 아이콘을 교체할 때 손을 떼기 전 드래그 중인 아이콘도 확인합니다.

## 접힘 재현과 회귀 테스트

Xcode에서 **Edit Scheme → Run → Arguments → Environment Variables**에 아래 변수 중 하나만 켜고 Debug로 실행합니다. 종료 후 해제합니다. 실기기 경첩 이벤트를 발생시키는 기능은 없습니다.

| 변수 | 값 | 검증할 동작 |
| --- | --- | --- |
| `UITEST_FOLD_Y` | `470.5` | 지정한 화면 Y에 가로 10pt 영역을 두고 위·아래 배치 확인 |
| `UITEST_FOLD_Y` | `190` | 검색 중 키보드를 띄우고 회전하여 포커스·입력값·위치 확인 |
| `UITEST_VERTICAL_FOLD` | `1` | 중앙에 세로 10pt 영역을 두고 좌우 배치 확인 |
| 모두 해제 | 기본값 | 일반 창 및 실제 기기의 분할 영역 사용 |

[PaneDivisionTests](../amiibolinkcontrollerTests/Interface/PaneDivisionTests.swift)는 경계 계산을, [SearchTests](../amiibolinkcontrollerTests/Interface/SearchTests.swift)는 검색 범위와 상태를 확인합니다. [SearchUITests](../amiibolinkcontrollerUITests/SearchUITests.swift)의 `testFocusedSearchFollowsHeightChanges`는 소프트웨어 키보드가 없으면 건너뛸 수 있습니다. 실제 기기에서는 세로 Flex에서 먼저 검색한 뒤 펼치는 순서와, 펼쳐서 검색한 뒤 접었다 다시 펼치는 순서를 각각 시험하세요.
