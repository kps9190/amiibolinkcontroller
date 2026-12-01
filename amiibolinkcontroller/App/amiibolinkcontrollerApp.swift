//
//  amiibolinkcontrollerApp.swift
//  amiibolinkcontroller
//
//  Created by ming on 11/30/26.
//

import SwiftUI

@main
struct amiibolinkcontrollerApp: App {
    @AppStorage(StartupScreen.preferenceKey) private var startupScreen = StartupScreen.defaultValue
    @State private var amiLoop = AmiLoopService()
    @State private var library = AmiiboLibrary(persistentCatalog: true)
    @State private var enteredApp = false

    var body: some Scene {
        WindowGroup {
            if enteredApp {
                ContentView(startupScreen: startupScreen)
                    .environment(amiLoop)
                    .environment(library)
            } else {
                ConnectionView(service: amiLoop) {
                    withAnimation { enteredApp = true }
                }
            }
        }
    }
}
