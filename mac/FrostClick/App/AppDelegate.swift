import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    let serviceProvider = SystemServiceProvider()
    weak var appState: FrostClickAppState?
    private var pendingHandoffURLs: [URL] = []
    private let launchDate = Date()
    private(set) var shouldSuppressInitialMainWindow = false
    private var userExplicitlyOpenedMainWindow = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        if let appleEvent = NSAppleEventManager.shared().currentAppleEvent,
           appleEvent.eventID == 0x4755524c {
            shouldSuppressInitialMainWindow = true
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let showInDock = SharedContainerStore().readSettings()?.general.showInDock ?? true
        if !showInDock {
            NSApp.setActivationPolicy(.accessory)
        }
        NSApp.servicesProvider = serviceProvider
        NSUpdateDynamicServices()
    }

    @MainActor
    func allowMainWindowPresentation() {
        userExplicitlyOpenedMainWindow = true
        shouldSuppressInitialMainWindow = false
    }

    @MainActor
    func hideAutoOpenedMainWindowIfNeeded() {
        guard shouldSuppressInitialMainWindow, !userExplicitlyOpenedMainWindow else { return }
        for window in NSApp.windows {
            if window.title.contains("QuickExtensions") || window.title.contains("快捷扩展"),
               !window.title.contains("文件信息"),
               !window.title.contains("快捷动作") {
                window.orderOut(nil)
                window.close()
            }
        }
    }

    @MainActor
    func attach(appState: FrostClickAppState) {
        self.appState = appState
        appState.applyDockVisibility(appState.showInDock, keepWindowFront: false)
        hideAutoOpenedMainWindowIfNeeded()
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
        Task { @MainActor in
            allowMainWindowPresentation()
            if !flag {
                appState?.onOpenSettingsWindow?()
            } else {
                sender.activate(ignoringOtherApps: true)
            }
        }
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { @MainActor in
            appState?.refreshIntegrationStatus()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let allHandoff = !urls.isEmpty && urls.allSatisfy {
            $0.scheme == FrostClickConstants.urlScheme && $0.host == FrostClickConstants.handoffHost
        }
        Task { @MainActor in
            if allHandoff,
               !userExplicitlyOpenedMainWindow,
               Date().timeIntervalSince(launchDate) < 2.5 {
                shouldSuppressInitialMainWindow = true
                hideAutoOpenedMainWindowIfNeeded()
            }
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
