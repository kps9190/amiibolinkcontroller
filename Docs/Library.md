# 보관함, SwiftData와 ZIP

[인수인계](Handover.md) · [화면](Interface.md) · [Bluetooth](Bluetooth.md) · [배포 절차](Maintenance.md)

## 어떤 저장소를 고쳐야 하는가

[앱 진입점](../amiibolinkcontroller/App/amiibolinkcontrollerApp.swift)은 일반 실행에서 `AmiiboLibrary(persistentCatalog: true)`를 만듭니다. [AmiiboLibrary](../amiibolinkcontroller/Data/Library/AmiiboLibrary.swift)는 같은 SwiftData 저장소에서 배포 카탈로그와 개인 보관함을 읽은 뒤 `refresh(.rows)`로 화면에 보여 줄 목록을 만듭니다.

| 계층 | 저장 내용 | 수명과 복구 기준 |
| --- | --- | --- |
| [AmiiboCatalogStore](../amiibolinkcontroller/Data/Catalog/AmiiboCatalogStore.swift) | 배포 폴더·행·BIN·사진·설치 버전 | `AmiiboCatalog` SwiftData 구성, CloudKit 비활성화. 검증을 통과한 새 배포본으로 교체 |
| [UserLibraryStore](../amiibolinkcontroller/Data/Library/Storage/UserLibraryStore.swift) | 직접 추가·복원한 폴더와 행, 사진, BIN, 즐겨찾기, 편집·삭제 기록 | 같은 SwiftData 구성의 [사용자 레코드](../amiibolinkcontroller/Data/Library/Storage/UserLibraryRecords.swift). 배포본 교체 시 유지 |
| [LibraryContents](../amiibolinkcontroller/Data/Library/Storage/LibraryContents.swift) | 화면에 적용할 사용자 변경분 | 메모리에 보관하는 값 타입. 구버전 JSON을 읽을 때도 사용 |
| [LibraryIndex와 FavouriteIndex](../amiibolinkcontroller/Data/Library/Models/LibraryIndex.swift) | 표시 순서와 폴더별 행, ID별 위치, 별표 조회용 매핑 | 메모리에 재구축. 백업 원본으로 저장하지 않음 |
| AppStorage·UserDefaults | 시작 탭, 즐겨찾기 보기 방식, 기기별 마지막 모드와 전송 이름 | 사용자 설정과 [기기 이력](../amiibolinkcontroller/Bluetooth/DeviceHistory.swift). 개인 ZIP에 미포함 |

### 기존 설치본의 첫 실행

1. 기존 SwiftData 구성 이름 `AmiiboCatalog`와 배포 모델을 유지합니다. 폴더, 데이터, 첨부 파일, 별표·삭제 기록과 이전 상태를 위한 모델만 추가합니다.
2. [LegacyLibrary](../amiibolinkcontroller/Data/Library/Storage/LegacyLibrary.swift)가 `Application Support/<번들 ID>/amiibo-library.json`을 읽습니다. 구버전에서 초기화 도중 종료되어 `.resetting`만 남았으면 설치 버전이 양수일 때만 복구합니다.
3. 사용자 레코드와 검증 전 상태를 한 번에 저장합니다. 새 컨텍스트로 다시 읽어 ID, 공유 파일, 사진, 순서, 즐겨찾기와 편집·삭제 기록을 원본과 대조합니다. 같으면 검증 완료 상태를 저장하고 원본을 정리합니다. 검증 전에 종료되면 다음 실행에서 대조부터 재개합니다.
4. 읽기·저장·검증에 실패하면 원본을 유지하고 보관함 변경, 초기화, 가져오기와 내보내기를 차단합니다. 원본 JSON이나 DB를 삭제하지 마세요. [이전 테스트](../amiibolinkcontrollerTests/Library/UserLibraryMigrationTests.swift)로 동일 조건에서 재현합니다.

**테스트 격리** — `AmiiboLibrary()`는 메모리 전용입니다. `url:`을 전달하면 해당 경로에서 구버전 JSON을 찾고, 경로 뒤에 `.store`를 붙인 테스트 DB에 배포본과 사용자 데이터를 저장합니다. 테스트만을 위한 별도 디렉터리를 사용합니다.

```swift
import Foundation
import Testing
@testable import amiibolinkcontroller

@MainActor
@Test func handoverFolderSurvivesReopening() {
    let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
    let file = root.appending(path: "library.json")
    defer { try? FileManager.default.removeItem(at: root) }

    let first = AmiiboLibrary(url: file, language: "ko")
    let saved = first.addGame(title: "테스트 폴더", subtitle: "")
    let reopened = AmiiboLibrary(url: file, language: "ko")
    #expect(saved)
    #expect(reopened.games.first?.title == "테스트 폴더")
}
```

카탈로그 자체의 재실행을 시험할 때는 `AmiiboCatalogStore(url:)`에 별도 DB 경로를 지정합니다. [CatalogTests](../amiibolinkcontrollerTests/Library/CatalogTests.swift)의 영속화 사례를 참고하세요.

## 폴더·행·파일 ID가 다른 이유

[CatalogManifest](../amiibolinkcontroller/Data/Catalog/CatalogManifest.swift)의 `items`는 공통 제목, `entries`는 특정 폴더와 항목의 연결 및 설명입니다. [CatalogRecords](../amiibolinkcontroller/Data/Catalog/CatalogRecords.swift)는 둘을 조합해 행을 저장합니다. [LibraryEntries](../amiibolinkcontroller/Data/Library/Models/LibraryEntries.swift)는 화면과 저장 계층에서 쓰는 값 타입입니다.

| 키 | 어디에 쓰는가 | 예시 |
| --- | --- | --- |
| `game.id` / `gameID` | 폴더 탐색, 폴더 사진, 이동 목적지 | 숲, 바다 |
| `entry.id` / `tag.id` | 한 행의 편집·삭제·즐겨찾기 기록 | 숲-A, 바다-A |
| `item.id` | 배포 명세의 참조, BIN 및 항목 사진의 파일명 | `544344454d4f2d41` |
| `tag.dataID` | BIN, 사용자 사진, 별표 공유 | 배포 행은 `item.dataId ?? item.id`, 직접 만든 행은 기본적으로 자체 행 ID |

**예를 들어** 숲-A와 바다-A가 같은 데이터를 참조한다고 가정합니다.

1. 숲-A를 즐겨찾기에 추가하면 `contents.favourites`에는 숲-A의 행 ID가 들어갑니다. 두 행의 별은 채워지지만 즐겨찾기 검색에는 선택한 숲-A만 나옵니다.
2. 바다-A에서 별을 해제하면 `removeFavourite`가 같은 `dataID`로 묶인 선택 ID를 제거합니다. 두 행은 폴더에 그대로 남습니다.
3. 숲-A에 다시 별을 붙이고 **목록**에서 숲-A를 삭제하면 `removeTags`가 남은 첫 행인 바다-A에 별표를 넘깁니다. 로컬 BIN과 사진은 마지막 참조가 사라질 때 정리합니다.
4. 숲-A의 이름만 바꾸면 그 행의 제목만 달라집니다. BIN을 교체하면 같은 `dataID`를 쓰는 바다-A도 새 파일을 사용합니다. 편집 시 교체 파일이 없어도 기존 BIN을 로컬에 저장합니다. 사진은 새로 선택한 경우에만 로컬 사진을 갱신합니다.

## 변경과 저장이 일어나는 순서

```mermaid
sequenceDiagram
    participant V as 편집 화면
    participant L as AmiiboLibrary
    participant J as UserLibraryStore
    participant I as 화면 인덱스
    V->>L: addTag 또는 editTag
    L->>L: 현재 행과 폴더 확인, 변경분 복사
    L->>J: 이전 값과 변경본을 비교해 달라진 레코드만 저장
    alt 디스크 쓰기 성공
        J-->>L: 완료
        L->>I: 변경 범위에 따라 refresh
        L-->>V: true, 시트 닫기
    else 디스크 쓰기 실패
        J-->>L: 오류
        L-->>V: false, 기존 상태와 초안 유지
    end
```

- [AmiiboEditorView](../amiibolinkcontroller/Views/Games/AmiiboEditorView.swift)는 새 항목의 이름, BIN 선택과 사진 변환 완료를 확인합니다. [AmiiboTagFile](../amiibolinkcontroller/Data/Library/Storage/AmiiboTagFile.swift)의 `readBinary`는 확장자, 빈 파일, 크기를 검사합니다. `addTag` 자체의 검사는 빈 데이터 여부이므로 새 진입점에서도 입력 검증을 거쳐야 합니다.
- `editTag`는 최신 인덱스에서 ID로 행을 다시 찾습니다. 직접 만든 행은 `tags`에서 수정하고, 카탈로그 행은 `editedTags`에 행과 목적지 폴더를 함께 남깁니다. 제목을 직접 바꾸면 이전 대체 언어 이름은 검색에서 빠집니다.
- `deleteTag`와 `deleteGame`은 다시 나타나면 안 되는 카탈로그 ID를 `deletedTagIDs`, `deletedGameIDs`에 기록합니다. 이동한 행을 삭제한 뒤 원래 위치로 되살아나는 문제는 목적지와 삭제 기록을 함께 확인합니다.
- `refresh(.rows)`는 전체 목록을 만들고 즐겨찾기도 갱신합니다. `.favourites`는 선택된 행과 폴더만 다시 계산합니다. `.files`는 파일 교체 전용이며 행의 이름이나 설명을 바꿀 때 쓰면 검색 결과가 낡습니다.
- `visibleGames`는 배포 순서를 유지하고 빠진 로컬·편집 폴더를 덧붙입니다. `visibleTags`는 동일 ID의 로컬 행을 우선하고 카탈로그의 편집본을 반영합니다. 원본에서 사라진 편집본도 보존합니다.

## 가져오기와 내보내기의 경계

[CatalogUpdateView.apply](../amiibolinkcontroller/Views/Settings/CatalogUpdateView.swift)에서 작업을 한 번만 시작합니다. 파일은 [LibraryFileReader](../amiibolinkcontroller/Data/Library/Storage/LibraryFileReader.swift)로 접근 권한을 얻고, 원격은 [LibraryDownload](../amiibolinkcontroller/Data/Library/Import/LibraryDownload.swift)에서 응답 코드·최종 HTTPS 주소·크기를 확인합니다. 두 경로는 [LibraryImport](../amiibolinkcontroller/Data/Library/Import/LibraryImport.swift)의 `init(data:)`에서 만납니다.

1. 루트 또는 바로 아래 폴더에 `catalog.json`이 한 개 있어야 합니다. `__MACOSX` 등의 보조 항목을 거른 뒤 명세가 있는 폴더를 파일 경로의 기준으로 삼습니다.
2. `kind == "tagcabin-export"`이면 `catalogVersion`이 없어야 합니다. [LibraryBackup](../amiibolinkcontroller/Data/Library/Import/LibraryBackup.swift)은 폴더·행 ID와 참조 경로를 확인합니다. 같은 `dataId`에서 서로 다른 BIN이나 사진을 가리키면 실패합니다.
3. 배포본에는 `catalogVersion`이 필요합니다. [CatalogPackage](../amiibolinkcontroller/Data/Catalog/CatalogPackage.swift)는 파일과 실제 BIN 내부 ID를 검사합니다. `AmiiboCatalogStore.install`은 버전·ID 중복·참조를 검증한 뒤 레코드와 버전을 한 번에 저장합니다. 실패 시 `context.rollback()`으로 미저장 변경을 취소합니다.
4. UI는 파일을 다 읽은 뒤 취소 여부를 확인하고 `library.importPackage`를 호출합니다. 이전 버전이 이미 저장된 상황에서 `rollback()`이 과거 설치본까지 되돌려 주지는 않습니다.
5. 개인 백업은 `LibraryContents.merge`로 병합합니다. 로컬에 같은 ID가 있거나 편집본이 있으면 건너뜁니다. 삭제했던 항목을 백업에서 다시 추가할 때는 해당 삭제 기록을 지웁니다. 두 번째 복원 때 사용자가 바꾼 이름이나 별표를 덮어쓰지 않는지 봅니다.

**내보내기**는 [SettingsView.exportLibrary](../amiibolinkcontroller/Views/Settings/SettingsView.swift) → `makeExport` → [LibraryExportSnapshot](../amiibolinkcontroller/Data/Library/Export/LibraryExportSnapshot.swift) → [LibraryExportDocument.makeZIP](../amiibolinkcontroller/Data/Library/Export/LibraryExportDocument.swift) 순입니다. 보관함의 모든 표시 대상이 기준이고 현재 검색 결과나 선택된 폴더에 한정되지 않습니다. `bins/tag-1.bin` 같은 순번 경로를 쓰며 사용자 제목을 경로로 사용하지 않습니다.

### ZIP 용량과 사진 검사

[LibraryArchive](../amiibolinkcontroller/Data/Library/LibraryArchive.swift)의 `readManifest`로 명세를 먼저 읽습니다. ZIP 종류를 확인한 뒤 각 가져오기 경로에서 명세 크기를 뺀 한도로 시작합니다. BIN과 사진을 읽을 때 같은 `reader`를 사용해야 합계가 유지됩니다. 파일마다 새로 만들거나 값 타입인 `reader`를 복사하면 이전 파일의 사용량이 누락될 수 있습니다.

- `read`는 남은 총량과 개별 파일 한도를 확인한 뒤 실제 바이트 수와 체크섬을 검사합니다.
- `readImage`는 같은 절차에 이미지 형식, 프레임 수, 해상도 검사를 추가합니다. 허용 경로와 확장자는 ZIP 종류에 따라 달라서 각 가져오기 경로에서 확인합니다.

### 복원 실패 진단

| 증상 | 확인 위치와 판단 |
| --- | --- |
| 새 설치처럼 비어 있고 오류가 함께 보임 | `AmiiboLibrary.init`에서 `loadError`를 확인합니다. 저장소 열기, 구버전 JSON 디코딩, 이전 결과 대조 중 실패한 단계를 확인하고 원본을 보존합니다. 알림을 닫아도 저장 차단은 남습니다. |
| 파일 앱에서는 가져오지만 서버에서 실패 | 직접 주소인지, 최종 응답이 2xx·HTTPS인지, 서버 제한 16 MiB를 넘는지 확인합니다. 파일 앱의 개인 백업 한도는 128 MiB입니다. |
| ZIP이 열리지만 가져오기 거부 | 중복 명세, 폴더 깊이, 대소문자, `kind`와 버전, 실제 파일 경로, 공유 ID 충돌 순으로 확인합니다. 예전 `data.json`은 지원하지 않습니다. |
| 백업 생성은 성공했는데 복원 실패 | 스냅샷의 `binPath`는 옵셔널이고 복원은 모든 행에 BIN을 요구합니다. 파일 없는 기존 행이나 복원 크기를 초과한 ZIP도 확인합니다. 성공 알림만으로 왕복 가능성을 보장할 수 없습니다. |
| 카탈로그 갱신 후 예전 내용이 보임 | 로컬 복원 행, `editedTags`, `files[dataID]` 순으로 덮어쓴 값이 있는지 봅니다. ‘알파’ 표시로는 실제 설치 버전을 구분할 수 없습니다. |

아래 진단은 **개인 백업**의 명세와 참조만 검사합니다. 내용과 파일 이름을 출력하지 않고 원본을 변경하지 않습니다. 저장 위치에 맞게 인자만 바꾸세요. 최종 판정은 빈 시험 환경에서 복원하여 확인합니다.

```sh
python3 - "$HOME/Downloads/TagCabin Export.zip" <<'PY'
import json, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    names = set(z.namelist())
    candidates = [n for n in names if n == 'catalog.json' or
                  (n.count('/') == 1 and n.endswith('/catalog.json') and not n.startswith('__MACOSX/'))]
    if len(candidates) != 1:
        raise SystemExit('명세 수를 확인하세요')
    path = candidates[0]
    if z.getinfo(path).file_size > 8 * 1024 * 1024:
        raise SystemExit('명세 크기를 확인하세요')
    doc = json.loads(z.read(path))
    if doc.get('kind') != 'tagcabin-export':
        raise SystemExit('개인 백업인지 확인하세요')
    base = path[:-len('catalog.json')]
    rows = doc['entries']
    missing = sum(not r.get('binPath') or base + r['binPath'] not in names for r in rows)
    print('폴더', len(doc['games']), '행', len(rows), 'BIN 누락 행', missing)
PY
```

## 카탈로그 초기화와 중단 복구

[SettingsView](../amiibolinkcontroller/Views/Settings/SettingsView.swift)의 `resetCatalog` 확인창에서 ‘모두 삭제’를 선택한 경우에만 `AmiiboLibrary.resetCatalog()`가 실행됩니다. 기기 초기화는 별도 `resetDevice` 경로입니다. 둘을 같은 명령에 연결하지 않습니다.

1. `AmiiboCatalogStore.reset()`은 배포본, 설치 버전과 사용자 데이터를 같은 컨텍스트에서 지우고 한 번만 저장합니다. 실패하면 전체 변경을 취소합니다. 이전 완료 표시는 보존합니다.
2. 저장 성공 후 메모리의 카탈로그, 개인 변경분, 오류와 인덱스를 비웁니다. `resetID`가 바뀌면 이전 폴더 선택을 해제하고 초기화 전에 시작한 ZIP 요청 결과를 무시합니다.
3. 배포본만 갱신하는 `install`은 사용자 레코드에 손대지 않습니다. 기기 이력, 앱 설정과 파일 앱에 저장한 ZIP도 보관함 초기화 대상에서 제외합니다.

[초기화 테스트](../amiibolinkcontrollerTests/Library/CatalogResetTests.swift)에서 동일 버전 재설치, 영속 저장소 재개방, 중단 시점별 복구, 잘못된 파일 경로를 확인합니다. [설정 UI 테스트](../amiibolinkcontrollerUITests/SettingsUITests.swift)의 `testCatalogResetRequiresConfirmation`은 임시 테스트 데이터로 취소와 삭제를 모두 실행합니다.

## 새 필드 추가

예를 들어 행마다 메모를 저장한다면 다음 순서로 영향 범위를 확인합니다.

1. 메모가 행별인지 공유 파일별인지 먼저 결정합니다. 행별 값은 `tag.id`, 여러 폴더에서 같아야 하는 값은 `dataID`가 기준입니다.
2. 로컬 모델의 과거 JSON에 키가 없어도 디코딩할 수 있도록 옵셔널 또는 명시적 기본값 디코딩을 사용합니다. 선언부의 초기값만으로 합성된 `Decodable`이 누락 키를 처리한다고 가정하지 않습니다.
3. `addTag`와 `editTag`의 새 객체 생성, `reviseTag`, 삭제 후 정리 경로를 모두 검사합니다. 검색 대상이면 `matchesSearch`와 `.rows` 갱신도 수정합니다.
4. 배포본에도 필요한 속성이라면 명세, SwiftData 레코드와 `value(korean:)`, 이전 DB 열기 테스트까지 추가합니다. 사용자 전용 필드는 UserLibraryRecords의 변환과 UserLibraryStore의 읽기·저장 경로를 함께 수정합니다.
5. 개인 백업의 `Manifest`, 스냅샷 생성, 검증과 `merge`를 양방향으로 바꿉니다. 호환이 깨질 경우 이전 스키마를 읽는 경로를 먼저 준비합니다.
6. [보관함 테스트](../amiibolinkcontrollerTests/Library/AmiiboLibraryTests.swift)에서 이전 JSON, 폴더 이동, 공유 BIN의 한 행 삭제를 확인합니다. [카탈로그 테스트](../amiibolinkcontrollerTests/Library/CatalogTests.swift)에서 갱신, 내보내기, 새 환경 복원, 반복 복원을 확인합니다.
