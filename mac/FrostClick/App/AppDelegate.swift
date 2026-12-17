import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    let serviceProvider = SystemServiceProvider()
    weak var appState: FrostClickAppState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = serviceProvider
        NSUpdateDynamicServices()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { @MainActor in
            appState?.refreshIntegrationStatus()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            for url in urls {
                appState?.handleHandoffURL(url)
            }
        }
    }
}
