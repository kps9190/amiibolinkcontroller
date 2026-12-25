import SwiftUI

/// 첫 화면에 필요한 레이아웃과 시트만 관리한다. 연결 후 계속 버튼과 건너뛰기 버튼은 모두 enterApp을 호출한다.
/// 기기 그림이 숨겨진 동안에도 위치를 전달해야 스플래시가 도착할 좌표를 구할 수 있다.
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
            let size = geometry.size
            if let fold = geometry.activeFold {
                let area = fold.firstSize(in: size)
                TwoPaneView(division: fold) {
                    deviceArtwork(size: min(293, max(0, min(area.width, area.height) - 32)))
                } second: {
                    // 조작 영역만 스크롤해 큰 글씨에서도 버튼이 접힌 선을 넘지 않도록 한다.
                    ScrollView {
                        controls(spacing: 12, rowPadding: 5)
                            .frame(maxWidth: 340)
                            .padding(16)
                            .frame(maxWidth: .infinity)
                    }
                    .defaultScrollAnchor(.center, for: .alignment)
                    .scrollBounceBehavior(.basedOnSize)
                    .multilineTextAlignment(.center)
                }
            } else {
                standardLayout(size: size)
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .connect: AmiLoopDevicePicker(service: service)
            case .guide: GettingStartedView()
            }
        }
    }

    private func standardLayout(size: CGSize) -> some View {
        // 닫힌 Duo처럼 높이가 부족한 가로 화면에서는 기기와 버튼을 좌우로 배치한다.
        let isShortLandscape = size.width > size.height && size.height < 520

        return ScrollView {
            if isShortLandscape {
                HStack(spacing: 24) {
                    deviceArtwork(size: min(240, size.width * 0.34, max(0, size.height - 32)))
                    controls(spacing: 12, rowPadding: 5)
                        .frame(maxWidth: 340)
                }
                .frame(maxWidth: .infinity, minHeight: max(0, size.height - 32))
                .padding(16)
            } else {
                VStack(spacing: 22) {
                    deviceArtwork(size: min(293, max(0, size.width - 40)))
                    controls(spacing: 22, rowPadding: 12)
                }
                // 남는 높이는 위아래에 균등하게 둬 기기 이미지와 버튼을 한 묶음으로 가운데에 놓는다.
                .frame(maxWidth: .infinity, minHeight: max(0, size.height - 40), alignment: .center)
                .padding(20)
            }
        }
        .multilineTextAlignment(.center)
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
    }

    private func deviceArtwork(size: CGFloat) -> some View {
        Color.clear
            .frame(width: size, height: size)
            .overlay {
                if showsDevice {
                    DeviceTurntable()
                        .transition(.identity)
                }
            }
            .anchorPreference(key: ConnectionDeviceFrame.self, value: .bounds) { $0 }
    }

    private func controls(spacing: CGFloat, rowPadding: CGFloat) -> some View {
        VStack(spacing: spacing) {
            if service.state == .ready {
                Text("기기와 연결되었습니다")
                    .font(.title3.bold())
                VStack(spacing: 0) {
                    LabeledContent("기기 정보", value: service.profile?.rawValue ?? "—")
                        .padding(.vertical, rowPadding)
                    Divider()
                    LabeledContent("펌웨어 버전", value: service.firmware ?? "—")
                        .padding(.vertical, rowPadding)
                    Divider()
                    LabeledContent("현재 모드", value: service.modeTitle ?? "—")
                        .padding(.vertical, rowPadding)
                    Divider()
                    LabeledContent("현재 데이터", value: service.lastWrittenName ?? "—")
                        .padding(.vertical, rowPadding)
                }
                .frame(maxWidth: 340)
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
                Button("연결하지 않고 앱으로", action: enterApp)
                    .buttonStyle(.glass)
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
