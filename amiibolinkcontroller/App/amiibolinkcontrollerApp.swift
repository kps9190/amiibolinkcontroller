import SwiftUI

@main
struct amiibolinkcontrollerApp: App {
    @State private var amiLoop = AmiLoopService()
    @State private var library: AmiiboLibrary = {
        #if DEBUG
        // UI 테스트가 제공한 임시 보관함은 실제 사용자 저장소와 분리한다.
        if let contents = ProcessInfo.processInfo.environment["UITEST_LIBRARY_JSON"] {
            let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
            try? Data(contents.utf8).write(to: url)
            return AmiiboLibrary(url: url)
        }
        #endif
        return AmiiboLibrary(persistentCatalog: true)
    }()

    var body: some Scene {
        WindowGroup {
            AppEntryView()
                .environment(amiLoop)
                .environment(library)
        }
    }
}
