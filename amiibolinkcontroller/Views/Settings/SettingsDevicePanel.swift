import SwiftUI

struct SettingsDevicePanel: View {
    let service: AmiLoopService
    let hasCatalog: Bool
    let connect: () -> Void

    private var catalogStatus: String {
        hasCatalog ? String(localized: "알파") : "—"
    }

    var body: some View {
        if service.state == .ready {
            HStack(spacing: 12) {
                Image(.amiloop)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 128)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("기기 모델: \(service.profile?.rawValue ?? "—")")
                    Text("펌웨어 버전: \(service.firmware ?? "—")")
                    Text("데이터 버전: \(catalogStatus)")
                    Text("현재 모드: \(service.modeTitle ?? "—")")
                    Text("현재 데이터: \(service.lastWrittenName ?? "—")")
                }
                .font(.subheadline)
            }
            .padding(.vertical, 12)
        } else {
            Button("기기 연결", action: connect)
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(service.state != .idle)
                .frame(maxWidth: .infinity, minHeight: 146)
        }
    }
}
