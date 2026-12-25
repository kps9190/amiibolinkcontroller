# TagCabin

TagCabin은 태그 데이터를 폴더와 즐겨찾기로 정리하고, 호환 Bluetooth 기기에 쓰는 iPhone·iPad 앱입니다. 보관 중인 BIN 파일을 가져와 이름, 설명, 사진을 붙일 수 있습니다.

## 데이터 업데이트

배포 파일은 [TagCabin_Data.zip](https://raw.githubusercontent.com/kps9190/amiibolinkcontroller/main/TagCabin_Data.zip)입니다. 앱의 **설정 → 데이터 업데이트**에서 아래 두 방법 중 하나로 가져올 수 있습니다.

### GitHub에서 바로 받기

1. **서버 주소**에 아래 ZIP 다운로드 주소를 붙여넣습니다.
2. **서버에서 받기**를 누릅니다.

```text
https://raw.githubusercontent.com/kps9190/amiibolinkcontroller/main/TagCabin_Data.zip
```

### 다운로드한 ZIP 가져오기

1. [TagCabin_Data.zip 다운로드](https://raw.githubusercontent.com/kps9190/amiibolinkcontroller/main/TagCabin_Data.zip)를 누르고 파일 앱에 저장합니다.
2. TagCabin에서 **설정 → 데이터 업데이트 → ZIP 파일 선택**을 누릅니다.
3. 압축을 풀지 않은 `TagCabin_Data.zip`을 선택합니다.

업데이트는 설치된 데이터보다 최신 버전일 때 적용됩니다. 직접 추가하거나 편집한 항목과 즐겨찾기는 보존됩니다.

## 내 데이터 내보내기

**설정 → 데이터 내보내기**에서 현재 보관함 전체를 `TagCabin Export.zip`으로 저장합니다. 가져온 데이터와 직접 만든 항목, 빈 폴더, 즐겨찾기, BIN 파일과 사진이 포함됩니다. 수정하거나 이동한 항목은 현재 상태로 저장되고 삭제한 항목은 제외됩니다.

복원할 때는 **설정 → 데이터 업데이트 → ZIP 파일 선택**에서 압축을 풀지 않고 선택하세요. 기존 보관함에 병합되며 직접 편집한 항목은 유지됩니다.

## 사용 방법과 프로젝트 자료

처음 설치하면 보관함이 비어 있습니다. 배포용 ZIP은 GitHub에 별도로 두며, 앱은 사용자가 선택한 파일이나 주소에서만 데이터를 가져옵니다. 현재 배포본은 버전 1입니다. 이전 테스트에서 더 높은 버전을 가져온 경우 이 파일로 자동 교체되지 않습니다.

- [사용 설명서](Docs/UserGuide.md) · [User guide in British English](Docs/UserGuide.en-GB.md)
- [개발·테스트·배포 매뉴얼](Docs/Maintenance.md) · [카탈로그 제작](Catalog/README.md)
- [아이콘과 화면 설계 원본](Design/README.md) · [App Store 소개 자료](Distribution/AppStore/파일%20안내.md)
- [시연용 데이터](Distribution/Review/Demo) · [원본 화면 캡처](Distribution/Captures)

앱이 만드는 개인 백업 `TagCabin Export.zip`은 별도 파일입니다. 개인 보관함을 복원할 때는 직접 내보낸 ZIP을 선택하세요.
