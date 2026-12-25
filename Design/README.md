# 디자인 작업 파일

| 위치 | 용도 |
| --- | --- |
| [Figma](Figma) | 화면 설계 원본 `App Project.fig` |
| [Icon](Icon) | 기본·민트 골드 Blender 모델, GLB, 아이콘 미리보기, 잠금 위치와 뒷면 렌더 |
| [QA/Flex](QA/Flex) | 즐겨찾기가 비었을 때와 데이터가 있을 때의 분할 화면 비교 |

## 앱에 반영하는 순서

1. Blender에서 `Icon Model.blend` 또는 `Mint Gold Edition.blend`를 엽니다. 외형은 렌더 이미지와, 배터리 커버 잠금 위치는 `Rear Detail - Locked.png`와 비교합니다.
2. 아이콘을 바꾸려면 [AppIcon.icon](../amiibolinkcontroller/AppIcon.icon)의 레이어와 자산을 갱신합니다. 모델을 저장해도 앱 아이콘이 자동으로 바뀌지 않습니다.
3. 연결 화면은 [Turntable](../amiibolinkcontroller/Resources/Turntable)의 WebP 프레임을 사용합니다. 교체 시 파일명과 순서, 크기 비율, 옆면에서 색상이 바뀌는 시점을 확인합니다.
4. 스플래시의 전송 동작은 [DeviceTransferSplash.swift](../amiibolinkcontroller/App/Launch/DeviceTransferSplash.swift), 사용 이미지는 [Assets.xcassets](../amiibolinkcontroller/Assets.xcassets)에서 관리합니다.
5. 소개 이미지를 편집하려면 [App Store 자료 안내](../Distribution/AppStore/파일%20안내.md)를 참고합니다.

이 폴더는 제작 원본 보관용입니다. 앱 타깃에 통째로 추가하지 않습니다.
