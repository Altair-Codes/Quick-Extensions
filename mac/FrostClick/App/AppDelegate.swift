import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    let serviceProvider = SystemServiceProvider()
    weak var appState: FrostClickAppState?
    private var pendingHandoffURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = serviceProvider
        NSUpdateDynamicServices()
    }

    @MainActor
    func attach(appState: FrostClickAppState) {
        self.appState = appState
        guard !pendingHandoffURLs.isEmpty else { return }
        let urls = pendingHandoffURLs
        pendingHandoffURLs.removeAll()
        for url in urls {
            appState.handleHandoffURL(url)
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { @MainActor in
            appState?.refreshIntegrationStatus()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            guard let appState else {
                pendingHandoffURLs.append(contentsOf: urls)
                return
            }
            for url in urls {
                appState.handleHandoffURL(url)
            }
        }
    }
}
