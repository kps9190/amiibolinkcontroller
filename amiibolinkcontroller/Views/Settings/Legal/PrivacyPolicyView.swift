import Foundation
import SwiftUI

struct PrivacyPolicyView: View {
    var body: some View {
        List {
            Section("수집하는 정보") {
                Text("TagCabin은 계정을 요구하지 않으며 광고나 사용 분석을 위해 개인정보를 수집하지 않습니다.")
            }
            Section("기기 연결 및 로컬 저장") {
                Text("Bluetooth는 호환 기기를 찾고 연결하여 선택한 데이터를 전송하는 데 사용됩니다. 가져온 파일, 목록, 즐겨찾기, 앱 설정, 연결 기기별 마지막 모드와 전송 항목은 기기에 저장됩니다. 앱은 이 정보를 개발자에게 전송하지 않습니다.")
            }
            Section("서버에서 데이터 받기") {
                Text("서버에서 받기를 선택하면 앱은 사용자가 지정한 HTTPS 서버에서 업데이트 파일을 요청합니다. 해당 서버는 접속 IP 주소 등 일반적인 요청 정보를 받을 수 있으며, 이 정보의 처리는 해당 서버 운영자의 정책을 따릅니다.")
            }
            Section("데이터 삭제 및 문의") {
                Text("앱 안에서 직접 추가한 항목을 삭제하거나 앱을 삭제하여 앱의 로컬 데이터를 제거할 수 있습니다. 파일 앱으로 내보낸 복사본은 파일 앱에서 삭제할 수 있습니다. Bluetooth 권한은 iOS 설정에서 변경할 수 있습니다.")
                if let supportURL = webURL(for: "SupportURL") {
                    Link("앱 지원", destination: supportURL)
                }
            }
            if let publishedURL = webURL(for: "PrivacyPolicyURL") {
                Link("웹에서 개인정보 처리방침 보기", destination: publishedURL)
            }
        }
        .navigationTitle("개인정보 처리방침")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 앱에 포함된 본문은 오프라인에서도 표시한다. 외부 링크는 AppInfo.plist에서 읽어 개별적으로 검사한다.
    private func webURL(for key: String) -> URL? {
        guard let address = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              let url = URL(string: address), url.scheme == "https",
              let host = url.host(), !host.isEmpty else { return nil }
        return url
    }
}
