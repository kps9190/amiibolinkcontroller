import SwiftUI

@main
struct amiibolinkcontrollerApp: App {
    @State private var amiLoop = AmiLoopService()
    @State private var library = AmiiboLibrary(persistentCatalog: true)

    var body: some Scene {
        WindowGroup {
            AppEntryView()
                .environment(amiLoop)
                .environment(library)
        }
    }
}
