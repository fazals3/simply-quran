import SwiftUI
import UIKit
import AppIntents

@main
struct SimplyQuran: App {
    
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }

    init() {
        MushafFontRegistrar.registerBundledFonts()
        DispatchQueue.main.async {
            _ = QuranSearch.shared
        }
    }
}
