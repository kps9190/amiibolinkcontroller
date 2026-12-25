# TagCabin 개발·테스트·배포 매뉴얼

[사용 설명서](UserGuide.md) · [제작 원본](../Design/README.md) · [App Store 자료](../Distribution/AppStore/파일%20안내.md)

## 1. 프로젝트 열기

저장소 루트에서 `open amiibolinkcontroller.xcodeproj`를 실행하고 `amiibolinkcontroller` 스킴을 선택합니다. 최소 타깃은 iOS 26입니다. 접힘 관련 API를 컴파일할 수 있는 SDK가 필요합니다. 정리 시점의 빌드 환경은 Xcode 27.3.1입니다. Swift Package Manager는 저장소의 `Package.resolved`를 기준으로 ZIPFoundation을 복원합니다.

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
| 데이터 | `Data/Catalog`는 배포본 검증과 SwiftData 저장, `Data/Library`는 로컬 변경분, 화면 인덱스, 백업을 관리합니다. |
| 번역 | `Localizable.xcstrings`의 ko와 en을 함께 수정합니다. 영어에는 Favourites, colour 등 영국식 표기를 씁니다. |

### 화면 변경 시 지킬 동작

- 시작 탭 설정은 다음 진입 때 적용합니다. 검색 중 키보드 높이가 달라져도 검색어와 포커스를 보존합니다.
- 일반 화면과 넓은 화면의 검색 필드가 동시에 나타나지 않게 합니다. 접힘 감지는 iOS 27.1 이상에서만 사용합니다. 검색 결과와 검색 바는 동일한 키보드 안전 영역을 따릅니다.
- 선택기에서는 길게 누른 뒤 손을 뗄 때만 탭을 확정합니다. 설정에서는 검색을 닫습니다.
- 공통 행의 `favouritesOnly`가 참일 때 휴지통은 즐겨찾기만 해제해야 합니다. 삭제 확인이 필요한 목록과 구별합니다.
- 새 알림은 `Views/Components/AlertBinding.swift`의 `Binding(presenting:)`으로 선택된 알림과 표시 여부를 동기화할 수 있습니다.

## 3. 보관함 저장과 복원

1. `AmiiboCatalogStore`는 사용자가 가져온 배포본을 SwiftData에 저장합니다. 앱 최초 실행 시 외부 ZIP을 자동으로 읽지 않습니다.
2. `Storage/LibraryContents.swift`에는 사용자 폴더와 행, 삭제 기록, 편집본, 사진, BIN, 즐겨찾기를 저장합니다. Application Support 아래의 번들 ID 폴더에 `amiibo-library.json`을 원자적으로 기록합니다. 로드 실패 상태에서 빈 보관함으로 덮어쓰지 않습니다.
3. `Models/LibraryIndex.swift`는 카탈로그와 로컬 변경분을 합칩니다. 행 ID는 특정 폴더의 항목을, `dataID`는 여러 행이 공유할 수 있는 BIN과 사진을 가리킵니다. 폴더 이동 후에는 목적지 폴더를 기준으로 표시합니다.
4. 행이 바뀌면 목록과 즐겨찾기 인덱스를 모두 갱신합니다. 별표 변경은 즐겨찾기 인덱스만 갱신합니다. 첨부 파일 교체에는 목록 재구성이 필요 없습니다.
5. `Export/LibraryExportSnapshot.swift`는 화면에 남은 전체 보관함의 스냅샷을 만듭니다. 같은 데이터를 참조하는 행은 ZIP에서 하나의 파일을 공유합니다. 사용자 입력 이름을 ZIP 경로로 직접 사용하지 않습니다.
6. `Import/LibraryImport.swift`는 루트 또는 한 단계 아래에 있는 단 하나의 `catalog.json`을 읽습니다. `LibraryArchive.swift`에서 압축 해제 크기와 체크섬을 확인합니다. 형식 판정은 ZIP의 외부 이름과 무관합니다.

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
- 새 ZIP은 별도 임시 경로에서 만듭니다. 이미지가 있다면 `--images`를 사용합니다. 재생성 후 사진과 출처 기록(`photo-sources.json`)이 유지됐는지 확인합니다.
- 앱에 입력할 때는 README의 직접 다운로드 URL을 사용합니다. 확장자가 없는 서버 경로를 입력하면 앱은 `catalog.zip`을 덧붙입니다. GitHub에서 사용하는 파일명에는 밑줄이 있습니다.
- 새 배포본을 루트에 교체한 다음 `python3 Scripts/verify.py`를 실행합니다. 업로드 후 실제 다운로드한 파일과 로컬 파일을 비교합니다. JSON이나 파일 이름만 바꿔서 기존 ZIP의 내용을 대체하지 않습니다.

## 5. Bluetooth 진단

공통 서비스는 `6E400001-B5A3-F393-E0A9-E50E24DCCA9E`입니다. 같은 접미사에 쓰기는 `6E400002`, 알림은 `6E400003`으로 시작합니다. 광고 이름 AmiLoop와 AmiiboLink를 대소문자 구별 없이 비교합니다.

- 검색할 때는 시스템에 이미 연결된 기기와 새로 발견한 기기를 함께 확인합니다. 연결 후 서비스, 특성, 알림 구독 순으로 진행합니다. AmiLoop은 펌웨어 응답까지 기다립니다. AmiiboLink는 구독을 마치면 준비됩니다.
- 검색과 최초 연결은 각각 15초, 개별 명령 응답은 8초입니다. 연결 재시도와 기기 재발견의 시간은 `AmiLoopService.Timing`에서 관리합니다. 오류가 난 단계를 먼저 확인합니다.
- `operate`는 작업 전체를 직렬화합니다. `send`는 한 프레임의 쓰기 확인과 필요한 알림이 모두 도착할 때까지 기다립니다. 수신 순서가 바뀌어도 continuation은 한 번만 재개합니다.
- 전송 사본은 540바이트로 맞추며 보관한 BIN은 유지합니다. AmiLoop은 앞 532바이트와 고정 꼬리 8바이트를 128바이트 네 조각과 28바이트 한 조각으로 나눕니다. 프레임은 시작 02, 길이, 본문, 길이와 본문의 XOR, 종료 03 순입니다. 쓰기 명령은 87, 모드는 8A, 펌웨어 조회는 89입니다.
- AmiiboLink는 고정 시작 패킷 3개, 20바이트 데이터 조각 27개, 종료 패킷 2개를 순차 전송합니다. 명령은 `AmiiboLinkProtocol.swift`에서 따로 관리합니다.
- 기기별 설정과 마지막 쓰기 이름은 `DeviceHistory.swift`의 로컬 기록입니다. 완료 표시와 실제 NFC 판독은 별도로 검증합니다. 초기화 시험에는 덮어써도 되는 기기만 사용합니다.

## 6. 테스트와 제출 전 점검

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
