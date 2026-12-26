# Bluetooth 연결과 쓰기 진단

[인수인계](Handover.md) · [화면](Interface.md) · [보관함](Library.md) · [회귀 테스트](Maintenance.md)

이 문서는 저장소의 구현을 기준으로 설명합니다. 새 펌웨어에서도 같은 응답이 온다고 가정하기 전에 시험 기기에서 확인하세요. **앱의 전송 완료, 앱에 저장한 마지막 전송 이름, 리더가 읽은 실제 태그 내용**은 서로 다른 관측값입니다.

## 연결을 여는 세 경로

- 시작 화면의 [ConnectionView](../amiibolinkcontroller/Views/Connection/ConnectionView.swift)는 연결 후 ‘계속’을 표시합니다.
- [SettingsView](../amiibolinkcontroller/Views/Settings/SettingsView.swift)는 준비 상태에서 기기 정보를 표시하고 모드 변경과 초기화를 제공합니다.
- [AmiiboTagRow.beginWrite](../amiibolinkcontroller/Views/Library/AmiiboTagRow.swift)는 연결되지 않았으면 선택기를 엽니다. 시트가 닫힐 때 `ready`를 확인한 뒤 BIN을 다시 조회합니다. 파일 연결이 필요하면 `writeAfterImport`가 연결만 할지 전송까지 할지 결정합니다.

세 경로가 [AmiLoopDevicePicker](../amiibolinkcontroller/Views/Connection/AmiLoopDevicePicker.swift)와 같은 [AmiLoopService](../amiibolinkcontroller/Bluetooth/AmiLoopService.swift) 인스턴스를 사용합니다. 선택기는 `ready`에서 닫힙니다. 사용자가 검색·연결·재시도 도중 닫으면 `disconnect()`를 호출합니다. 기기 목록의 8자리 표시는 CoreBluetooth UUID의 뒷부분입니다.

## 연결 상태와 내부 준비 단계

```mermaid
stateDiagram-v2
    [*] --> idle
    idle --> scanning: scan
    scanning --> connecting: connect
    scanning --> idle: 취소 또는 미발견
    connecting --> retrying: 최초 링크 실패 중 재시도 가능
    retrying --> connecting: 동일 UUID 재발견
    retrying --> idle: 취소 또는 재발견 실패
    connecting --> ready: finishSetup
    connecting --> disconnecting: 준비 실패 또는 취소
    connecting --> idle: 연결 실패 종료
    ready --> disconnecting: 해제 또는 통신 오류
    ready --> idle: 외부 연결 해제
    disconnecting --> idle: finishConnection
```

`state`는 화면이 볼 상태이고 `setupStage`는 `connecting` 내부의 단계입니다. Debug 콘솔에서 `[TagCabin Bluetooth]`로 필터링합니다. 마지막 `Waiting for …`와 최초 오류를 함께 기록합니다.

| 단계 | 진입과 다음 콜백 | 확인할 조건 |
| --- | --- | --- |
| 검색 | `scan → centralManagerDidUpdateState → startScan` | Bluetooth 권한과 전원을 확인합니다. 시스템 연결 기기를 먼저 등록하고 광고 검색을 병행합니다. 목록은 UUID로 중복을 제거합니다. |
| `link` | `connect → didConnect` | 시스템에 이미 연결돼 있어도 앱 차원에서 `manager.connect`가 필요합니다. 선택한 주변 기기 객체와 단계가 맞아야 합니다. |
| `services` | `discoverServices → didDiscoverServices` | 공통 서비스 UUID를 찾습니다. |
| `characteristics` | `discoverCharacteristics → didDiscoverCharacteristicsFor` | 쓰기 특성은 `.write`, 수신 특성은 `.notify` 또는 `.indicate`를 지원해야 합니다. |
| `notifications` | `setNotifyValue → didUpdateNotificationStateFor` | 현재 수신 특성의 구독에 성공해야 합니다. AmiiboLink는 이 단계에서 준비가 끝납니다. |
| `firmware` | `send(handshake) → firmware(from:)` | AmiLoop만 조회합니다. 최근 끊긴 같은 기기는 350ms 기다리고 다시 현재 세션인지 확인합니다. |
| 준비 완료 | `finishSetup` | 타이머·단계를 정리하고 [DeviceHistory](../amiibolinkcontroller/Bluetooth/DeviceHistory.swift)에서 표시값을 복원한 뒤 `ready`로 바꿉니다. |

[프로필 선택](../amiibolinkcontroller/Bluetooth/Protocol/AmiiboDeviceProfile.swift)은 광고 이름을 대소문자 구별 없이 AmiLoop, AmiiboLink와 비교합니다. 광고의 로컬 이름이 없으면 `peripheral.name`을 사용합니다. 펌웨어 조회 결과로 모델을 다시 판정하지 않습니다.

| GATT 역할 | UUID |
| --- | --- |
| 공통 서비스 | `6E400001-B5A3-F393-E0A9-E50E24DCCA9E` |
| 쓰기 | `6E400002-B5A3-F393-E0A9-E50E24DCCA9E` |
| 수신 알림 | `6E400003-B5A3-F393-E0A9-E50E24DCCA9E` |

## 타임아웃과 취소

| 시간 | 범위 | 만료 시 동작 |
| --- | --- | --- |
| 15초 | 일반 검색 | 여전히 검색 중이고 목록이 비어 있을 때만 `scanTimedOut` |
| 15초 / 10초 | 최초 링크 / 재시도 링크 | 첫 링크에서만 한 차례 재시도 가능 |
| 3초 | 이전 링크의 취소 콜백 대기 | 콜백이 오지 않아도 재시도 대기를 종료 |
| 1초 + 최대 6초 | 재시도 전 대기와 선택 기기 재탐색 | 시스템 연결 목록 우선, 그다음 같은 UUID의 광고를 탐색 |
| 15초 | 서비스·특성·알림 구독 전체 | `configurationTimedOut`. 각 단계마다 15초가 새로 생기지 않음 |
| 8초 | 개별 `send` | 펌웨어 조회는 `firmwareTimedOut`, 일반 명령은 `timedOut` |

- `retryLink`는 `.link`에서만 허용됩니다. 최초 타이머 만료 시 기존 연결을 취소하고 콜백을 기다립니다. `didFailToConnect`로 이미 실패가 확정된 경우에는 특정 연결 오류에서 바로 재탐색 절차로 넘어갑니다. 전송 중인 패킷을 자동 재전송하지 않습니다.
- `clearSession`은 특성과 대기 요청을 정리하지만 재탐색용 기기 정보는 남깁니다. `end`는 오류를 보관하고 취소를 요청합니다. `finishConnection`은 기기 참조와 목록을 비우고 `idle`로 전환합니다.
- `device === peripheral`, 특성 객체와 단계 검사를 유지합니다. UUID가 같더라도 이전 연결의 늦은 콜백이 새 요청을 완료하면 안 됩니다.
- [ConnectionIssue](../amiibolinkcontroller/Bluetooth/AmiLoopService+Errors.swift)는 오류마다 새 ID를 발급합니다. 재설정 안내는 연결 준비·펌웨어·응답 시간 초과 등에만 붙입니다. 검색 미발견이나 권한 오류는 별도로 처리합니다.

## 쓰기 요청 한 건의 수명

```mermaid
sequenceDiagram
    participant R as AmiiboTagRow
    participant S as AmiLoopService
    participant P as CBPeripheral
    R->>S: upload(data, name)
    S->>S: operate에서 ready와 busy 확인
    loop 프로필별 패킷
        S->>S: pending 설정, 응답 타이머 시작
        S->>P: writeValue withResponse
        par 독립 콜백
            P-->>S: didWriteValueFor
        and 응답을 요구하는 명령
            P-->>S: didUpdateValueFor
        end
        S->>S: completeIfReady, 응답 검증, 진행률 갱신
    end
    S->>S: 마지막 전송 이름 기록
    S-->>R: 완료 또는 오류
```

`busy`는 한 작업 전체에 걸린 잠금이고 `pending`은 한 프레임에 대한 대기입니다. `send`는 `maximumWriteValueLength(for: .withResponse)`를 확인합니다. 쓰기 확인과 알림은 도착 순서가 바뀔 수 있어 따로 기록합니다. `complete`는 타이머를 취소하고 `pending`을 비운 뒤 continuation을 한 번만 재개합니다. 도중에 실패하면 해당 패킷에서 멈추며 앞서 전달된 패킷이 기기에서 취소됐다고 가정할 수 없습니다.

### 기기별 바이트 규칙

[공통 전송 사본](../amiibolinkcontroller/Bluetooth/Protocol/AmiiboTagPayload.swift)은 원본 앞 540바이트를 사용하고 짧으면 뒤를 0으로 채웁니다. 보관함의 BIN 원본은 변경하지 않습니다. 아래 바이트 표기는 16진수입니다.

| 항목 | [AmiLoop](../amiibolinkcontroller/Bluetooth/Protocol/AmiLoopProtocol.swift) | [AmiiboLink](../amiibolinkcontroller/Bluetooth/Protocol/AmiiboLinkProtocol.swift) |
| --- | --- | --- |
| 쓰기 데이터 | 앞 532바이트 뒤에 `00 00 00 00 80 80 00 00` | 정규화된 540바이트 그대로 |
| 순서 | 128바이트 4개와 28바이트 1개, 번호 0부터 | 시작 3개, 데이터 27개, 종료 2개, 데이터 번호 1부터 |
| 데이터 프레임 | 본문 `87 · 마지막 여부 · 번호 · 조각`을 `02 · 본문 길이 · 본문 · XOR · 03`으로 감쌈 | `DD AA 00 14 · 20바이트 조각 · 00 · 번호` |
| 일반 쓰기 응답 | 시작·끝, 길이, 길이부터 체크섬까지의 XOR 검사 | 알림을 기다리며 별도의 AmiLoop 형식 검사는 없음 |
| 모드 | `8A`와 [모드 번호](../amiibolinkcontroller/Bluetooth/Protocol/AmiLoopMode.swift) 0·1·2, 응답은 `frame([0x00])`과 비교 | 모드별 고정 본문 사용 |
| 초기화 | 빈 태그 쓰기 뒤 초기화. 마지막 명령은 GATT 쓰기 확인만 대기 | 자체 초기화 명령의 쓰기 확인과 응답 대기 |

AmiLoop의 최대 쓰기 프레임은 128 + 3 + 4 = 135바이트, AmiiboLink의 데이터 프레임은 20 + 6 = 26바이트입니다. `frameTooLarge`가 발생하면 실제 연결의 쓰기 가능 길이와 비교합니다. 임의로 프레임을 쪼개면 기기가 기대하는 조각 번호와 길이가 달라질 수 있습니다.

## 문의별 확인 순서

| 증상 | 중단점과 확인 사항 |
| --- | --- |
| iOS 설정에는 연결됐는데 앱이 준비되지 않음 | `startScan`의 기존 기기 조회, `didConnect`, 구독 완료 순으로 봅니다. 마지막으로 통과한 단계를 기록합니다. |
| 연결 직후 기기 버튼을 눌렀더니 재연결 실패 | `didDisconnectPeripheral`, `recentlyDisconnected`, `retryTarget`을 확인합니다. 사용자가 취소한 경우 재탐색을 계속하면 안 됩니다. |
| 쓰기 중 정지 | `pending.written`과 `pending.reply` 중 어느 값이 없는지 봅니다. 응답을 요구하지 않는 초기화 명령은 예외입니다. |
| 완료됐는데 이전 데이터가 읽힘 | 선택한 행의 `dataID`와 로컬 파일 우선순위, 프로필과 모드, 완료된 패킷 수를 대조합니다. 리더에서 기기를 떼었다가 다시 스캔하고 서로 다른 시연 데이터의 실제 내용을 비교합니다. |
| ‘현재 데이터’가 다름 | `lastDeviceWrite.<프로필>.<UUID>`, `lastDeviceMode.<프로필>.<UUID>`는 앱의 성공 이력입니다. 외부에서 변경한 내용은 반영되지 않습니다. |
| 초기화 두 번째 명령에서 실패 | 빈 태그 전송은 이미 완료됐을 수 있습니다. 기기를 다시 읽어 보고, 완전 초기화 성공으로 기록하지 않습니다. |

## 프로필을 확장할 때

1. 광고 이름 매칭과 공통 서비스 UUID 가정부터 확인합니다. 다른 GATT 구성을 쓰면 서비스의 정적 특성 선택과 기존 연결 조회도 함께 검토합니다.
2. 전송 사본의 길이와 패킷 순서는 기기별 프로토콜에서 정합니다. `AmiiboDeviceProfile`의 `acceptsModeReply`와 `acceptsWriteReply`는 수신한 응답을 판정합니다. 초기화 전 빈 태그가 필요한지와 마지막 명령의 알림을 기다릴지는 각각 `requiresBlankTagBeforeReset`, `resetExpectsReply`에서 정합니다. 연결 직후 펌웨어 조회는 `AmiLoopService`에서 확인합니다.
3. [프로토콜 테스트](../amiibolinkcontrollerTests/Bluetooth/AmiiboDeviceProtocolTests.swift)에 첫·마지막 패킷, 총 개수, 짧은 입력, 잘못된 응답 사례를 추가합니다. [이력 테스트](../amiibolinkcontrollerTests/Bluetooth/DeviceHistoryTests.swift)에서 모델과 UUID 간에 값이 섞이지 않는지 확인합니다.
4. 시험용 기기에서만 전송하고 모델·펌웨어·모드·실패 단계·소요 시간·판독 결과를 기록합니다. 공개 이슈에는 원본 BIN, 기기 전체 UUID, 사용자 항목명을 넣지 않습니다.
