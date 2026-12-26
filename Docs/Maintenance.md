# TagCabin 개발·테스트·배포 매뉴얼

[인수인계 시작](Handover.md) · [사용 설명서](UserGuide.md) · [제작 원본](../Design/README.md) · [App Store 자료](../Distribution/AppStore/파일%20안내.md)

## 1. 프로젝트 열기

저장소 루트에서 `open amiibolinkcontroller.xcodeproj`를 실행하고 `amiibolinkcontroller` 스킴을 선택합니다. 최소 타깃은 iOS 26입니다. 접힘 관련 API를 컴파일할 수 있는 SDK가 필요합니다. 정리 시점의 빌드 환경은 Xcode 27.3입니다. Swift Package Manager는 저장소의 `Package.resolved`를 기준으로 ZIPFoundation을 복원합니다.

처음에는 iPhone 시뮬레이터로 목록과 설정을 확인합니다. 실제 Bluetooth 전송에는 서명한 실기기 빌드와 호환 기기가 필요합니다. 팀과 서명 프로필 변경은 배포 설정과 별도로 검토합니다.

## 2. 수정할 파일 찾기

아래 경로는 [앱 소스](../amiibolinkcontroller) 기준입니다.

| 영역 | 진입점과 책임 |
| --- | --- |
| 앱 생명주기 | `App/amiibolinkcontrollerApp.swift`에서 보관함과 BLE 서비스를 생성해 환경에 주입합니다. |
| 스플래시·진입 | `App/Launch/AppEntryView.swift`, `DeviceTransferSplash.swift`가 연결 전 화면과 전환을 관리합니다. |
| 탭·검색 | `App/Navigation/MainTabState.swift`는 선택과 검색 상태, `MainTabView.swift`는 실제 화면 배치를 맡습니다. `Views/Search`에 결과와 하단 조작부가 있습니다. |
| 화면 분할 | `Views/Layout/PaneDivision.swift`가 화면과 접힘 영역을 대조합니다. 폴더 탐색은 같은 폴더의 `GameLibrarySplitView.swift`에서 처리합니다. |
| 목록과 편집 | `Views/Games`, `Views/Favourites`는 각 탭의 표시 방식을 정합니다. `Views/Library`에 공통 행, 사진 선택과 썸네일이 있습니다. |
| 연결·설정 | `Views/Connection`은 검색과 기기 선택, `Views/Settings`는 기기 패널·업데이트·법적 고지, `Views/Help`는 사용 방법을 담당합니다. |
| 통신 | `Bluetooth/AmiLoopService.swift`에 연결 수명과 타이머를 둡니다. `Bluetooth/Protocol`에는 명령·바이트 처리만 둡니다. |
| 데이터 | `Data/Catalog`는 배포본 검증과 공통 SwiftData 구성을 맡습니다. `Data/Library`는 사용자 레코드, 구버전 이전, 화면 인덱스와 백업을 관리합니다. |
| 번역 | `Localizable.xcstrings`의 ko와 en을 함께 수정합니다. 영어에는 Favourites, colour 등 영국식 표기를 씁니다. |

### 화면 변경 시 확인할 문서

[화면 상태와 전환](Interface.md)에서 탭 선택, 검색과 키보드의 수명, 실제 경첩과 가상 접힘 설정을 확인합니다. 테스트 스킴에 가상 환경 변수가 남아 있으면 실기기에서도 Debug 배치가 달라질 수 있습니다.

## 3. 보관함 저장과 복원

[저장소와 ZIP 구현](Library.md)에 사용자 변경분과 배포본의 우선순위, 공유 파일의 삭제, 새 필드 추가 및 진단 예제가 있습니다. 파일 한도는 [LibraryArchive](../amiibolinkcontroller/Data/Library/LibraryArchive.swift)와 [CatalogPackage](../amiibolinkcontroller/Data/Catalog/CatalogPackage.swift)를 기준으로 합니다.

| 구분 | 배포본 | 개인 백업 |
| --- | --- | --- |
| 대표 파일명 | `TagCabin_Data.zip` | `TagCabin Export.zip` |
| 명세 | `schemaVersion = 1`, 양수 `catalogVersion` | `schemaVersion = 1`, `kind = tagcabin-export`, 카탈로그 버전 없음 |
| 동작 | 높은 버전만 설치하고 사용자 변경분을 재적용 | 기존 로컬 행과 편집본을 우선하며 병합 |
| 용량 | ZIP 및 읽은 내용 각각 16 MiB 이내 | 로컬 ZIP 및 읽은 내용 각각 128 MiB 이내 |
| 사진 | 장당 256 KiB 이하 | 장당 2 MiB 이하 |
| BIN | 532, 540, 572바이트 | 비어 있지 않은 최대 64 KiB 파일 |

두 형식 모두 명세는 최대 8 MiB이며 사진은 가로와 세로 각각 1024픽셀 이하인 단일 프레임 JPEG·PNG·WebP를 사용합니다. 앱에서 새로 고른 사진은 긴 변을 최대 720픽셀로 맞춰 JPEG로 저장합니다. 서버 다운로드는 16 MiB로 제한하므로 큰 개인 백업은 파일 앱에서 선택합니다.

## 4. 카탈로그 배포

[제작 방법](../Catalog/README.md)에 따라 기존 ID를 유지하고 `Catalog/catalog.json`의 게임·항목·연결 관계와 두 언어 문구를 갱신합니다. BIN의 0x54부터 8바이트를 소문자 16진수로 표기한 값이 파일명과 일치해야 합니다.

- 최초 공개본의 기준 버전은 1입니다. 더 높은 시험 버전을 가져온 기기에는 버전 1이 적용되지 않습니다. 설정의 ‘알파’는 표시용이며 실제 비교에는 JSON의 숫자를 사용합니다.
- 새 ZIP은 별도 임시 경로에서 만듭니다. 이미지가 있다면 `--images`를 사용합니다. [build.py](../Catalog/build.py)는 명세·BIN·지정한 사진만 씁니다. 기존 `photo-sources.json`은 자동으로 복사되지 않으므로 사진을 바꿀 때 출처 기록도 대조해 별도로 반영합니다. 생성 로그에 BIN이 없는 항목이 표시되면 배포 전에 해결합니다.
- 앱에 입력할 때는 README의 직접 다운로드 URL을 사용합니다. 확장자가 없는 서버 경로를 입력하면 앱은 `catalog.zip`을 덧붙입니다. GitHub에서 사용하는 파일명에는 밑줄이 있습니다.
- 새 배포본을 루트에 교체한 다음 `python3 Scripts/verify.py`를 실행합니다. 업로드 후 실제 다운로드한 파일과 로컬 파일을 비교합니다. JSON이나 파일 이름만 바꿔서 기존 ZIP의 내용을 대체하지 않습니다.

### 버전과 배포 경로 확인

1. [명세](../Catalog/catalog.json)의 `catalogVersion`은 데이터 배포 순서입니다. 앱의 `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`과 별개입니다. 개인 백업에는 `catalogVersion`을 넣지 않습니다.
2. 배포 전 이전 카탈로그가 있는 시험 환경에서 직접 만든 항목, 편집본, 이동한 폴더와 별표가 유지되는지 확인합니다. 새 버전을 한 번 더 적용할 때 거부되는지도 확인합니다.
3. 이미 설치된 카탈로그에 문제가 있으면 이전 정상 내용을 **더 높은 버전**의 수정본으로 준비합니다. 원격 ZIP만 예전 파일로 되돌려도 설치된 숫자는 내려가지 않습니다. SwiftData 파일이나 이전 중인 사용자 JSON을 지우지 않습니다.
4. 원격 게시를 마친 뒤 아래 명령으로 웹 다운로드와 작업 트리를 대조합니다. HTTP 오류나 바이트 차이가 있으면 게시된 커밋과 주소를 먼저 확인합니다.

```sh
(
  set -e
  copy=$(mktemp)
  trap 'rm -f "$copy"' EXIT
  curl -fsSL https://raw.githubusercontent.com/kps9190/amiibolinkcontroller/main/TagCabin_Data.zip -o "$copy"
  cmp TagCabin_Data.zip "$copy"
)
```

## 5. Bluetooth 진단

[연결 상태와 패킷 매뉴얼](Bluetooth.md)에서 준비 단계, 제한 시간, 재검색 조건, 기기별 응답 차이를 확인합니다. 이슈 재현 시 Debug 콘솔의 마지막 준비 단계, 기기 모델, 모드, 전송 완료 여부와 별도 리더의 판독 결과를 각각 남깁니다. 소프트웨어 테스트만으로 실제 통신 성공을 판정하지 않습니다.

## 6. 테스트와 제출 전 점검

### 빠른 검증

별도 시험용 시뮬레이터를 준비합니다. 기본 보관함을 쓰는 UI 테스트에서는 로컬 데이터와 사용자 설정이 남을 수 있습니다. 아래 명령은 단위 테스트 전체와 주요 UI 시나리오 일곱 개를 실행합니다. 같은 이름의 기기가 여럿이면 `-destination`에 `platform=iOS Simulator,id=<UDID>`를 사용합니다.

```sh
ui=amiibolinkcontrollerUITests/amiibolinkcontrollerUITests
xcodebuild -project amiibolinkcontroller.xcodeproj -scheme amiibolinkcontroller \
  -destination 'platform=iOS Simulator,name=iPhone 16e' \
  -parallel-testing-enabled NO test \
  -only-testing:amiibolinkcontrollerTests \
  -only-testing:"$ui/testEnglishFavouritesSearchPrompt" \
  -only-testing:"$ui/testGuideCanBeOpenedFromLaunchAndSettings" \
  -only-testing:"$ui/testSettingsAlertNamesTheAction" \
  -only-testing:"$ui/testDataUpdateOffersServerAndZipFile" \
  -only-testing:"$ui/testStackedSearchBar" \
  -only-testing:"$ui/testSwipeLeftOffersEditingAndBinReplacement" \
  -only-testing:"$ui/testFocusedSearchFollowsHeightChanges"
```

[단위 테스트](../amiibolinkcontrollerTests)는 Swift Testing을, [UI 테스트](../amiibolinkcontrollerUITests)는 XCTest를 사용합니다. 콘솔 하단에서 두 결과와 건너뛴 테스트 수를 모두 확인합니다. 화면 테스트가 실패하면 Xcode의 테스트 보고서에서 첫 실패 직전의 캡처와 접근성 이름을 먼저 확인합니다.

| 수정한 부분 | 우선 실행할 테스트 |
| --- | --- |
| 앱 초기화, 설정, 번역 | [LaunchUITests](../amiibolinkcontrollerUITests/LaunchUITests.swift), [SettingsUITests](../amiibolinkcontrollerUITests/SettingsUITests.swift) |
| 검색 제스처, 키보드, 폴더 전환 | [SearchUITests](../amiibolinkcontrollerUITests/SearchUITests.swift), [Interface](../amiibolinkcontrollerTests/Interface) |
| 파일 선택, 사진, 카탈로그, 내보내기 | [LibraryUITests](../amiibolinkcontrollerUITests/LibraryUITests.swift), [Library](../amiibolinkcontrollerTests/Library) |
| 프로필·명령·모드 기록 | [Bluetooth](../amiibolinkcontrollerTests/Bluetooth)와 실제 기기 시험 |

`CatalogFixture`는 테스트 번들에서 `Catalog/catalog.json`만 읽고 식별자를 넣은 540바이트 시험용 BIN을 생성합니다. 단위 테스트가 파일을 찾지 못하면 [타깃 설정](../amiibolinkcontroller.xcodeproj/project.xcproj)에서 JSON이 테스트 리소스로 지정됐는지 확인하세요. 앱에 배포용 ZIP을 넣어 해결하면 새 설치가 비어 있어야 한다는 조건을 깨뜨립니다.

### 전체 테스트와 Release 구성 확인

저장소 루트에서 아래 명령을 실행합니다. 설치된 시뮬레이터 이름이 다르면 `xcrun simctl list devices available`에서 이름을 확인해 바꿉니다.

```sh
xcodebuild -project amiibolinkcontroller.xcodeproj -scheme amiibolinkcontroller \
  -destination 'platform=iOS Simulator,name=iPhone 16e' \
  -parallel-testing-enabled NO test

xcodebuild -project amiibolinkcontroller.xcodeproj -scheme amiibolinkcontroller \
  -derivedDataPath .build/ReleaseCheck -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build

python3 Scripts/verify.py \
  --app .build/ReleaseCheck/Build/Products/Release-iphoneos/amiibolinkcontroller.app
```

위 Release 명령은 앱 구성 확인용입니다. App Store 제출용 아카이브와 서명은 Xcode에서 별도로 진행합니다.

- **단위 테스트** — `amiibolinkcontrollerTests`의 Bluetooth, Library, Interface에서 패킷과 기기 기록, ZIP 병합과 재가져오기, 검색과 분할 계산을 확인합니다.
- **UI 테스트** — `amiibolinkcontrollerUITests`의 Launch, Settings, Library, Search에서 한국어와 영국 영어, 초기 화면, 검색 포커스, 수정 동작을 확인합니다. 테스트 데이터는 Debug 환경에서만 주입합니다.
- **실기기** — 같은 기기 재연결, 다른 기기 선택, 수동·순차·자동 모드에서 A와 B를 번갈아 전송한 뒤 실제 판독 결과를 확인합니다. 기기 버튼을 누른 뒤의 재연결도 확인합니다.
- **화면 전환** — 외부 화면의 가로·세로, 펼침과 Flex에서 각각 검색을 시작합니다. 키보드가 열린 상태로 펼쳤다 접으면서 검색창 개수, 위치, 입력 유지, 탭 선택기를 확인합니다. 시뮬레이터의 화면 회전만으로는 실제 접힘 전환을 검증할 수 없습니다.
- **백업** — 빈 폴더, 가져온 항목, 직접 만든 항목, 수정한 사진과 BIN, 즐겨찾기를 함께 내보내고 별도 빈 보관함에 복원합니다. 다시 가져와도 행 수가 늘지 않는지 확인합니다.

## 7. 공개 자료와 비공개 자료

[Design](../Design)과 [Distribution](../Distribution)은 저장소에서 관리합니다. 앱 타깃에는 실행에 필요한 `AppIcon.icon`, `Assets.xcassets`, `Resources/Turntable` 등만 둡니다. 저장소 루트의 ZIP, 설계 원본, 소개 이미지, 심사 자료를 앱의 리소스 복사 단계에 추가하지 않습니다. 웹 지원 페이지는 `public`에 있습니다.

[시연 파일](../Distribution/Review/Demo)의 A·B ZIP은 버전 2인 별도 카탈로그입니다. **비어 있는 시험 환경에서만 가져오세요.** 버전 1 위에 적용하면 배포 목록이 바뀝니다. C·D는 새 항목을 추가할 때 사용하는 개별 BIN입니다. 시연 순서는 ZIP 가져오기, 기기 연결, A 쓰기, B 쓰기, C·D 직접 추가입니다.

영상 원본은 로컬 `Distribution/Review/Video`에서만 관리합니다. 위치 정보가 들어 있으므로 공개 저장소에 추가하지 않습니다. 영상이 들어 있는 심사용 ZIP과 반복 생성 가능한 스크린샷 ZIP은 보관하지 않습니다. 로컬 `Reference`에는 예전 웹 작업, 내부 서식, 과거 패치를 둡니다. Git에서 새로 복제한 환경에는 두 비공개 폴더가 없습니다.

커밋 전에는 `git diff --cached --check`와 `python3 Scripts/verify.py`를 실행합니다. Git 추적 목록에 비공개 경로나 영상이 없는지 확인하고 Release 앱을 지정해 한 번 더 검사합니다. 검사는 배포 명세·BIN·ZIP 무결성, 추적 파일, 앱 안의 파일 경로와 원본 바이트를 확인합니다. 실제 화면 검수와 연결 시험은 별도로 진행합니다.


### 의존성과 라이선스 변경

ZIPFoundation 버전을 올릴 때는 패키지 잠금 파일, [고지 화면의 소스 링크](../amiibolinkcontroller/Views/Settings/Legal/LegalInformationView.swift), [번들 원문](../amiibolinkcontroller/Resources/Licenses/ZIPFoundation-LICENSE.txt)을 대조합니다. Bluetooth 구현의 참고 프로젝트는 [별도 고지 원문](../amiibolinkcontroller/Resources/Licenses/WebBluetooth-LICENSE.txt)과 연결됩니다. 두 고지는 앱에서 네트워크 없이 열리는지 확인하고 `testLegalInformationShowsBundledLicenseNotices`를 실행합니다.

## 8. 배포 인수인계 체크리스트

- [ ] `git status --short --branch`로 변경 범위를 확인하고 개인 서명 설정, 시연 영상, 사용자 백업이 섞이지 않았는지 확인합니다.
- [ ] 테스트에 사용한 커밋, Xcode·OS 버전, 통과·실패·건너뛴 항목과 실제 기기 결과를 기록합니다.
- [ ] 새 설치의 빈 보관함, 기존 버전에서 업그레이드한 보관함, 개인 백업 복원을 각각 확인합니다.
- [ ] [AppInfo.plist](../AppInfo.plist)의 Bluetooth 권한 문구, 개인정보 처리방침 URL과 지원 URL을 확인합니다. 앱 내 고지, [개인정보 페이지](../public/index.html), [지원 페이지](../public/support.html)의 내용이 일치하는지 봅니다.
- [ ] 앱 타깃의 번들 ID와 Apple 개발 팀, 마케팅 버전과 빌드 번호를 배포 대상과 대조합니다. 시뮬레이터 Debug 설정으로 서명을 판단하지 않습니다.
- [ ] Xcode에서 배포할 커밋을 기준으로 실제 기기용 Archive를 만들고, Organizer에서 아카이브의 앱과 버전 정보를 검토합니다. 필요하면 위 `--app` 인자에 아카이브 안의 `Products/Applications/*.app` 실제 경로를 지정해 다시 검사합니다.
- [ ] 제출 담당자에게 빌드 번호, 변경점, 호환 기기, 시연 절차와 미확인 사항을 전달합니다. 아카이브 생성, 업로드, 심사 제출은 각각 진행 여부를 기록합니다.
