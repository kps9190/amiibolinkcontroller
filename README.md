# TagCabin

iPhone과 iPad에서 BIN 파일을 폴더별로 정리하고 호환 Bluetooth 기기에 전송하는 SwiftUI 앱입니다. 기기를 연결하지 않아도 사진과 설명을 추가하고, 즐겨찾기에서 찾고, 보관함을 백업할 수 있습니다. 무선 전송에는 AmiLoop 또는 AmiiboLink 같은 호환 기기가 필요합니다.

[한국어 사용 설명서](Docs/UserGuide.md) · [English user guide](Docs/UserGuide.en-GB.md) · **[개발자 인수인계 시작하기](Docs/Handover.md)**

## 처음 사용하기

처음 설치한 앱에는 데이터가 없습니다. **연결하지 않고 앱으로 → 목록 → +**에서 폴더를 만드세요. 폴더 안에서 **+**를 누르고 이름과 BIN 파일을 지정하면 첫 항목이 만들어집니다. 여러 항목을 한 번에 가져오려면 아래 ZIP을 사용하세요.

## 데이터 업데이트

[TagCabin_Data.zip 다운로드](https://raw.githubusercontent.com/kps9190/amiibolinkcontroller/main/TagCabin_Data.zip) · 배포 버전 1

**서버에서 받기** — **설정 → 데이터 업데이트 → 서버 주소**에 다음 주소를 붙여넣고 **서버에서 받기**를 누릅니다.

```text
https://raw.githubusercontent.com/kps9190/amiibolinkcontroller/main/TagCabin_Data.zip
```

**파일에서 가져오기** — 위 링크에서 파일 앱에 저장한 뒤 **설정 → 데이터 업데이트 → ZIP 파일 선택**에서 압축을 풀지 않은 `TagCabin_Data.zip`을 선택합니다.

카탈로그는 현재 설치된 버전보다 높을 때만 교체됩니다. 이전 테스트에서 버전 8을 설치했다면 버전 1이 적용되지 않습니다. 직접 추가하거나 편집한 항목은 유지됩니다. 배포본에서 사라진 항목까지 보존하려면 업데이트 전에 전체 보관함을 내보내세요.

## 내 데이터 내보내기

**설정 → 데이터 내보내기**에서 `TagCabin Export.zip`을 파일 앱에 저장합니다. 가져온 데이터와 직접 만든 항목, 빈 폴더, 즐겨찾기, 사진, BIN이 포함됩니다. 수정하거나 이동한 항목은 현재 상태로 저장되고 삭제한 항목은 제외됩니다.

복원은 **설정 → 데이터 업데이트 → ZIP 파일 선택**에서 직접 내보낸 ZIP을 고릅니다. 기존 보관함과 병합하며 로컬 항목과 편집본을 우선합니다. 같은 화면에서 고르는 두 종류의 ZIP은 용도가 다릅니다.

| 파일 | 적용 방식 |
| --- | --- |
| `TagCabin_Data.zip` | 배포 카탈로그를 더 높은 버전으로 교체 |
| `TagCabin Export.zip` | 개인 백업에서 빠진 항목을 복원하고 기존 로컬 변경 유지 |

## 처음부터 다시 설정하기

**설정 → 카탈로그 초기화 → 모두 삭제**를 선택하면 앱의 폴더, 데이터, BIN, 사진, 즐겨찾기와 카탈로그 설치 버전이 사라집니다. 직접 추가하거나 수정한 내용도 삭제되므로 필요한 경우 먼저 **데이터 내보내기**로 백업하세요. 초기화 후에는 같은 버전의 ZIP도 다시 가져올 수 있습니다. 연결한 기기, 앱 설정과 파일 앱의 백업은 그대로 유지됩니다.

## 개발자 안내

저장소 루트에서 `open amiibolinkcontroller.xcodeproj`를 실행하고 `amiibolinkcontroller` 스킴으로 시작합니다. 앱 이름은 TagCabin입니다. 최소 타깃은 iOS 26이며, 이 저장소의 접힘 API를 빌드할 수 있는 SDK가 필요합니다.

| 하려는 일 | 먼저 볼 문서 |
| --- | --- |
| 처음 빌드하고 테스트 환경을 분리하기 | [인수인계 순서와 실습](Docs/Handover.md) |
| 탭, 검색, 키보드, Duo 분할, 시작 화면 수정 | [화면 상태와 전환](Docs/Interface.md) |
| 데이터 필드 추가, 삭제 복구, ZIP 호환성 진단 | [저장소와 파일 형식](Docs/Library.md) |
| 기기 연결 지연, 쓰기 실패, 프로토콜 변경 | [Bluetooth 상태와 패킷](Docs/Bluetooth.md) |
| 회귀 테스트, 카탈로그 제작, 제출 전 점검 | [개발·배포 절차](Docs/Maintenance.md) · [카탈로그 제작](Catalog/README.md) |

### 프로젝트 자료

- [화면 설계와 아이콘 모델](Design/README.md) · [App Store 소개 자료와 제출 안내](Distribution/AppStore/README.md)
- [iPhone](Distribution/AppStore/iPhone) · [iPhone Duo](Distribution/AppStore/iPhone%20Duo) · [iPad](Distribution/AppStore/iPad)에서 언어를 선택하면 제출용 PNG, Pixelmator Pro 문서, 화면 원본과 기기 합성본을 볼 수 있습니다.
- [심사용 시연 파일](Distribution/Review/Demo)에는 버전 2인 A·B 카탈로그가 있습니다. 버전 1을 교체할 수 있으니 별도 시험 환경에서 사용하세요.
- 배포 ZIP과 제작 자료는 앱 번들에서 제외합니다. 심사 영상 원본과 내부 참고 자료는 로컬에서만 관리합니다.
