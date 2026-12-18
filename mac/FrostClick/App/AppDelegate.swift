import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    let serviceProvider = SystemServiceProvider()
    weak var appState: FrostClickAppState?
    private var pendingHandoffURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let showInDock = SharedContainerStore().readSettings()?.general.showInDock ?? true
        if !showInDock {
            NSApp.setActivationPolicy(.accessory)
        }
        NSApp.servicesProvider = serviceProvider
        NSUpdateDynamicServices()
    }

    @MainActor
    func attach(appState: FrostClickAppState) {
        self.appState = appState
        appState.applyDockVisibility(appState.showInDock, keepWindowFront: false)
        guard !pendingHandoffURLs.isEmpty else { return }
        let urls = pendingHandoffURLs
        pendingHandoffURLs.removeAll()
        for url in urls {
            appState.handleHandoffURL(url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            Task { @MainActor in
                appState?.onOpenSettingsWindow?()
            }
        } else {
            sender.activate(ignoringOtherApps: true)
        }
        return true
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
