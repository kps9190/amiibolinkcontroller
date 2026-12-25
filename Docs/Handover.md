# 개발자 인수인계

[README](../README.md) · [화면](Interface.md) · [보관함](Library.md) · [Bluetooth](Bluetooth.md) · [테스트와 배포](Maintenance.md)

**첫날 목표**는 빈 시뮬레이터에서 새 항목을 만들고, 백업을 다른 환경에 복원한 뒤, 실제 기기 전송과 관련된 코드를 찾는 것입니다. 처음 세 단계는 기기나 배포용 계정이 없어도 됩니다.

## 1. 로컬 환경 확인

저장소 루트에 `amiibolinkcontroller.xcodeproj`와 `Scripts/verify.py`가 있어야 합니다. 아래 명령은 루트에서 실행합니다.

```sh
git status --short --branch
git log -1 --oneline
xcode-select -p
xcodebuild -version
xcrun simctl list devices available
python3 --version
python3 Scripts/verify.py
open amiibolinkcontroller.xcodeproj
```

- Xcode에서 `amiibolinkcontroller` 스킴과 사용 가능한 iPhone 시뮬레이터를 고릅니다. 이 문서 작성 시 확인한 조합은 Xcode 27.3, iOS 27.2 시뮬레이터입니다. 최소 배포 버전은 iOS 26.0입니다.
- [프로젝트 설정](../amiibolinkcontroller.xcodeproj/project.xcproj)의 앱 타깃은 Swift 5 언어 모드와 기본 MainActor 격리를 사용합니다. iOS 27.1 이상에서 사용하는 접힘 API가 컴파일 단계에서 보이지 않으면 선택한 Xcode와 SDK를 확인합니다.
- [Package.resolved](../amiibolinkcontroller.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved)는 ZIPFoundation 0.9.21을 고정합니다. 첫 실행 때 패키지 복원에는 네트워크가 필요할 수 있습니다. 프로젝트 파일에 서명 변경이 이미 있으면 작업 전후의 diff를 비교합니다.
- 검사 스크립트는 Git 인덱스도 읽습니다. GitHub에서 내려받은 소스 ZIP만 있는 환경에서는 `git clone`으로 받은 작업 트리를 사용합니다. 심사 영상과 내부 자료는 빌드에 필요하지 않습니다.

## 2. 코드를 읽는 순서

```mermaid
flowchart TD
    A["amiibolinkcontrollerApp"] --> B["AppEntryView"]
    A --> C["AmiiboLibrary"]
    A --> D["AmiLoopService"]
    B --> E["ConnectionView"]
    B --> F["MainTabView"]
    E --> D
    F --> G["목록 · 즐겨찾기 · 검색"]
    F --> H["SettingsView"]
    G --> C
    G --> I["AmiiboTagRow"]
    I --> D
    H --> C
    H --> D
    C --> J["SwiftData 배포본"]
    C --> K["LibraryContents 사용자 JSON"]
    D --> L["CoreBluetooth"]
    D --> M["DeviceHistory"]
```

화살표는 생성 또는 사용 관계입니다. 파일명에 남아 있는 `Game`은 화면의 폴더, `Tag`는 개별 데이터, `AmiLoopService`는 두 기기 모델이 함께 쓰는 연결 서비스입니다.

1. [앱 진입점](../amiibolinkcontroller/App/amiibolinkcontrollerApp.swift)에서 `@State`로 생성해 환경에 전달하는 두 객체를 확인합니다. 화면에서 별도 서비스나 보관함을 생성하면 연결·수정 상태가 공유되지 않습니다.
2. [AppEntryView](../amiibolinkcontroller/App/Launch/AppEntryView.swift)에서 `enteredApp`이 바뀌는 경로를 따라가고 [MainTabState](../amiibolinkcontroller/App/Navigation/MainTabState.swift)의 `current`, `scope`, `isSearching`을 확인합니다.
3. [AmiiboLibrary](../amiibolinkcontroller/Data/Library/AmiiboLibrary.swift)에서 `addTag → update → save → refresh` 순서로 읽습니다. 화면이 표시하는 항목과 디스크에 저장한 항목은 [LibraryIndex](../amiibolinkcontroller/Data/Library/Models/LibraryIndex.swift)에서 합쳐집니다.
4. [AmiiboTagRow](../amiibolinkcontroller/Views/Library/AmiiboTagRow.swift)의 `beginWrite`부터 [AmiLoopService](../amiibolinkcontroller/Bluetooth/AmiLoopService.swift)의 `upload → operate → writeTag → send`까지 따라갑니다. 전송할 바이트를 결정하는 곳은 [Protocol](../amiibolinkcontroller/Bluetooth/Protocol)입니다.

## 3. 인수인계 실습

### 실습 A · 저장과 복원

1. 빈 시뮬레이터에서 **연결하지 않고 앱으로**를 눌러 목록이 비어 있는지 봅니다. `UITEST_LIBRARY_JSON`이 스킴에 남아 있으면 해제합니다.
2. [Tag Demo C.bin](../Distribution/Review/Demo/Tag%20Demo%20C.bin)을 시뮬레이터 파일 앱에 저장합니다. 폴더 두 개를 만들고 첫 폴더에 C를 추가합니다. 별표를 붙인 뒤 두 번째 폴더로 이동합니다.
3. 앱을 완전히 종료하고 다시 열어 빈 첫 폴더, 이동한 항목, 즐겨찾기가 유지되는지 확인합니다. **설정 → 데이터 내보내기**에서 백업합니다.
4. 별도 빈 시뮬레이터에서 백업을 복원합니다. C의 이름을 바꾼 뒤 같은 백업을 다시 가져옵니다. 두 번째 폴더에 항목이 하나만 남고 바꾼 이름이 유지돼야 합니다.
5. 예상과 다르면 `LibraryContents.merge`와 `LibraryIndex.visibleTags`에 중단점을 둡니다. 같은 행의 `id`가 유지되는지, 로컬 행과 카탈로그 행을 동시에 표시하지 않는지 봅니다.

### 실습 B · 검색과 레이아웃

별표가 있는 C와 없는 D를 준비합니다. 목록에서 D가 검색되고 즐겨찾기에서는 나오지 않아야 합니다. [화면 매뉴얼](Interface.md)의 가상 접힘 설정을 적용해 검색 중 회전합니다. 첫 테스트는 기본 설정에서 수행하고, 가상 접힘 변수를 제거한 뒤 실제 화면에서도 확인합니다.

### 실습 C · 연결과 쓰기

승인된 시험용 기기에서만 진행합니다. [Bluetooth 매뉴얼](Bluetooth.md)의 단계별 로그를 열고 연결, 쓰기, 연결 해제, 같은 기기 재연결을 수행합니다. 완료 알림에 표시된 이름과 별도 리더의 실제 판독 결과를 구분해 기록합니다. 초기화는 기본 실습에 포함하지 않습니다.

### 실습 D · 한 항목의 이동 경로를 디버거로 확인하기

[시연용 A·B ZIP](../Distribution/Review/Demo/Tag%20Demo%20A%20and%20B.zip)을 **또 다른 빈 시험 환경**에 가져옵니다. 이 ZIP은 버전 2이고 버전 1 배포본을 교체할 수 있습니다. 아래 값은 시연 파일에 실제로 들어 있는 값입니다. 중단점을 하나씩 켜고 예상값을 확인한 뒤 다음 단계로 진행합니다.

| 중단점 | 확인할 값 | 값이 다를 때 |
| --- | --- | --- |
| `LibraryImport.init(data:)`의 헤더 판정 | `header.catalogVersion == 2`, `header.kind == nil` | 개인 백업을 잘못 골랐는지 확인합니다. |
| `AmiiboCatalogStore.install`의 명세 검증 뒤 | 게임 1개, 항목 2개, 연결 2개 | 파일과 명세가 같은 버전인지 확인합니다. |
| `AmiiboLibrary.refresh`에서 카탈로그 설치 직후 | 폴더 ID `tagcabin-demo`, 첫 행 ID `tagcabin-demo-a` | 앱 초기화 때도 호출되므로 가져오기 전후를 구분합니다. |
| `toggleFavourite`에서 A에 별표 추가 | `tag.id`는 `tagcabin-demo-a`, `tag.dataID`는 `544344454d4f2d41` | 행 식별자와 첨부 파일 식별자를 혼용했는지 봅니다. |
| `LibraryExportSnapshot.init`에서 내보내기 | 행 두 개, 선택한 행 하나. 해당 행의 BIN 경로는 `bins/`로 시작 | 검색이나 즐겨찾기에서 보이는 행만 전달하지 않았는지 확인합니다. |

이 실습은 연결하거나 쓰지 않고 마칠 수 있습니다. 실제 전송 시험에서는 응답 대기 중 디버거를 오래 멈추면 타임아웃을 유발할 수 있으니 단계별 로그를 우선 사용합니다.

## 4. 변경 요청을 받았을 때

| 요청 | 수정 시작점 | 함께 볼 대상 |
| --- | --- | --- |
| 목록의 문구나 아이콘 변경 | [MainTabIcons](../amiibolinkcontroller/App/Navigation/MainTabIcons.swift), [번역](../amiibolinkcontroller/Localizable.xcstrings) | 시작 화면 설정, 검색 범위, 드래그 중 채움 아이콘 |
| 데이터 속성 추가 | [LibraryEntries](../amiibolinkcontroller/Data/Library/Models/LibraryEntries.swift) | [새 필드 체크리스트](Library.md#새-필드-추가), 과거 백업과 기존 사용자 JSON |
| 폴더 이동 후 중복·소실 | [AmiiboLibrary](../amiibolinkcontroller/Data/Library/AmiiboLibrary.swift)의 `editTag` | 삭제 기록, 공유 BIN, 즐겨찾기, 재실행과 재가져오기 |
| 새 기기나 명령 추가 | [AmiiboDeviceProfile](../amiibolinkcontroller/Bluetooth/Protocol/AmiiboDeviceProfile.swift) | 프로필 선택, 알림·응답 요구 조건, 패킷 단위 테스트, 실제 기기 판독 |
| 데이터 서버 변경 | [CatalogPackage](../amiibolinkcontroller/Data/Catalog/CatalogPackage.swift)의 `downloadURL` | 최종 HTTPS 응답, 크기, 버전, 원격과 로컬 양쪽 테스트 |
| 지원 링크·라이선스 수정 | [AppInfo.plist](../AppInfo.plist), [Legal](../amiibolinkcontroller/Views/Settings/Legal) | [지원 웹페이지](../public/support.html), [개인정보 처리방침](../public/index.html), 오프라인 고지 |

## 5. 후임자에게 전달할 기록

변경을 넘길 때 아래 항목을 작업 기록에 채웁니다. 계정 비밀번호, 서명 인증서 개인 키, 사용자 BIN과 백업은 공개 문서에 넣지 않습니다.

```text
기준 브랜치와 커밋
앱 버전과 빌드 번호 / 배포 카탈로그 버전 / 개인 백업 스키마
Xcode와 SDK / 시험 기기와 OS / 언어와 화면 방향
재현 절차 / 예상 결과 / 실제 결과
수정한 진입점 / 유지해야 하는 기존 동작
자동 테스트 결과 / 실제 기기에서 확인한 범위 / 미확인 사항
이전 버전 호환성 / 실패 시 복구 방법 / 후속 담당자
```

저장소 접근, Apple 개발 팀·App Store Connect, 지원 사이트 배포 권한과 문의 메일 수신 여부는 인수인계 자리에서 각각 확인합니다. 접근 권한이 없어도 로컬에서 검증할 수 있는 범위는 [테스트와 배포](Maintenance.md)에 정리했습니다.
