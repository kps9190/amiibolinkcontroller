import SwiftUI

/// 폴더 사이드바가 없는 목록에서는 전송할 기기와 데이터를 동시에 확인할 수 있게 한다.
struct DeviceAndDataView<Content: View>: View {
    @Environment(AmiLoopService.self) private var service
    @Environment(AmiiboLibrary.self) private var library
    @State private var choosingDevice = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { geometry in
            if let fold = geometry.activeFold {
                TwoPaneView(division: fold) {
                    ScrollView {
                        SettingsDevicePanel(service: service, hasCatalog: library.catalogVersion != nil) {
                            choosingDevice = true
                        }
                        .padding(20)
                    }
                    .defaultScrollAnchor(.center, for: .alignment)
                    .scrollBounceBehavior(.basedOnSize)
                } second: {
                    content()
                }
            } else {
                content()
            }
        }
        .sheet(isPresented: $choosingDevice) {
            AmiLoopDevicePicker(service: service)
        }
    }
}
