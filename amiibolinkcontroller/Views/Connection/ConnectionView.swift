import SwiftUI

struct ConnectionView: View {
    let service: AmiLoopService
    let enterApp: () -> Void
    var showsDevice = true
    @State private var sheet: ConnectionSheet?

    private enum ConnectionSheet: Hashable, Identifiable {
        case connect, guide

        var id: Self { self }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 24)
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 293, maxHeight: 293)
                        .overlay {
                            if showsDevice {
                                DeviceTurntable()
                                    .transition(.identity)
                            }
                        }
                        .anchorPreference(key: ConnectionDeviceFrame.self, value: .bounds) { $0 }

                    if service.state == .ready {
                        Text("기기와 연결되었습니다")
                            .font(.title3.bold())
                        VStack(spacing: 0) {
                            LabeledContent("기기 정보", value: service.profile?.rawValue ?? "—")
                                .padding(.vertical, 12)
                            Divider()
                            LabeledContent("펌웨어 버전", value: service.firmware ?? "—")
                                .padding(.vertical, 12)
                            Divider()
                            LabeledContent("현재 모드", value: service.modeTitle ?? "—")
                                .padding(.vertical, 12)
                            Divider()
                            LabeledContent("현재 데이터", value: service.lastWrittenName ?? "—")
                                .padding(.vertical, 12)
                        }
                        .frame(maxWidth: 340)
                        Spacer(minLength: 20)
                        Button("계속", action: enterApp)
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                    } else {
                        Text("연결된 기기가 없습니다")
                            .font(.title3.bold())
                        Button("연결") { sheet = .connect }
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                        Button("사용 방법", systemImage: "questionmark.circle") { sheet = .guide }
                            .font(.subheadline)
                        Spacer(minLength: 20)
                        Button("연결하지 않고 앱으로", action: enterApp)
                            .buttonStyle(.glass)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .frame(minHeight: max(0, geometry.size.height - 40))
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .defaultScrollAnchor(.center, for: .alignment)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .connect: AmiLoopDevicePicker(service: service)
            case .guide: GettingStartedView()
            }
        }
    }
}

struct ConnectionDeviceFrame: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

#Preview {
    ConnectionView(service: AmiLoopService(), enterApp: {})
}
