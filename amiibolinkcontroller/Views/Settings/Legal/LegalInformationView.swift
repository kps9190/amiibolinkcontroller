import SwiftUI

/// 의존성이나 제작 자료가 바뀌면 여기에서 제공하는 고지 목록과 번들에 들어가는 원문을 함께 점검한다.
struct LegalInformationView: View {
    var body: some View {
        List {
            NavigationLink("개인정보 처리방침") {
                PrivacyPolicyView()
            }

            Section("오픈소스 라이선스") {
                ForEach(OpenSourceCredit.allCases) { credit in
                    NavigationLink {
                        LicenseDetailView(credit: credit)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(credit.name)
                            Text("MIT License")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("법적 정보")
    }
}

private enum OpenSourceCredit: String, CaseIterable, Identifiable {
    case zipFoundation = "ZIPFoundation-LICENSE"
    case webBluetooth = "WebBluetooth-LICENSE"

    var id: Self { self }

    var name: String {
        switch self {
        case .zipFoundation: "ZIPFoundation"
        case .webBluetooth: "AmiiboLink & AmiLoop WebBluetooth"
        }
    }

    var attribution: LocalizedStringKey {
        switch self {
        case .zipFoundation: "ZIP 파일 처리 라이브러리"
        case .webBluetooth: "Bluetooth 프로토콜의 Swift 구현에 사용한 원본 프로젝트"
        }
    }

    var sourceURL: URL? {
        switch self {
        case .zipFoundation: URL(string: "https://github.com/weichsel/ZIPFoundation/tree/0.9.21")
        case .webBluetooth: URL(string: "https://github.com/DanTheMan827/amiibolink-amiloop-webbluetooth/tree/a44429d503486572486d412ff813847fc2d13d6e")
        }
    }

    func loadLicense() -> String? {
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "txt") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}

private struct LicenseDetailView: View {
    let credit: OpenSourceCredit

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(credit.attribution)
                    .foregroundStyle(.secondary)
                if let source = credit.sourceURL {
                    Link("소스 코드 보기", destination: source)
                }
                if let license = credit.loadLicense() {
                    Text(verbatim: license)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                } else {
                    Text("라이선스 원문을 불러올 수 없습니다.")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(credit.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
