import SwiftUI

struct AppEntryView: View {
    @AppStorage(StartupScreen.preferenceKey) private var startupScreen = StartupScreen.defaultValue
    @Environment(AmiLoopService.self) private var amiLoop
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var enteredApp = false
    @State private var finishedSplash = false
    @State private var arrival = 0.0

    private var showingSplash: Bool { !finishedSplash && !reduceMotion }

    var body: some View {
        ZStack {
            if enteredApp {
                MainTabView(startupScreen: startupScreen)
                    .transition(entryTransition)
                    .zIndex(1)
            } else {
                connection
                    .transition(entryTransition)
            }
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }

    private var connection: some View {
        // 스플래시의 마지막 기기 위치를 연결 화면의 기기 위치에 맞춰 화면이 바뀔 때 튀지 않게 한다.
        ConnectionView(service: amiLoop, enterApp: openMainScreen, showsDevice: !showingSplash)
            .opacity(showingSplash ? arrival : 1)
            .allowsHitTesting(!showingSplash)
            .accessibilityHidden(showingSplash)
            .overlayPreferenceValue(ConnectionDeviceFrame.self) { anchor in
                if showingSplash {
                    GeometryReader { geometry in
                        DeviceTransferSplash(
                            destination: anchor.map { geometry[$0] },
                            artworkArea: geometry.activeFold?.firstSize(in: geometry.size),
                            arrival: arrival
                        )
                    }
                    .task {
                        do {
                            try await Task.sleep(for: .seconds(DeviceTransferSplash.duration))
                            withAnimation(.easeInOut(duration: 0.46)) {
                                arrival = 1
                            } completion: {
                                finishedSplash = true
                            }
                        } catch {}
                    }
                }
            }
    }

    private var entryTransition: AnyTransition {
        reduceMotion ? .opacity : .push(from: .trailing)
    }

    private func openMainScreen() {
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.35)) {
            enteredApp = true
        }
    }
}
