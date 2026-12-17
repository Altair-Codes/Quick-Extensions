import SwiftUI

@main
struct FrostClickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = FrostClickAppState()
    @State private var updateManager = AppUpdateManager()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("霜键 · FrostClick", id: "settings-main") {
            MainSettingsView(state: appState, updateManager: updateManager)
                .frame(minWidth: 780, minHeight: 520)
                .onAppear {
                    wireDelegates()
                    updateManager.triggerStartupCheckIfNeeded()
                }
                .onOpenURL { url in
                    appState.handleHandoffURL(url)
                }
        }
        .defaultSize(width: 960, height: 640)

        Window("文件信息 · FrostClick", id: "file-info") {
            FileInfoWindowView(items: appState.fileInfoItems)
        }
        .defaultSize(width: 520, height: 400)

        MenuBarExtra("霜键", systemImage: "cursorarrow.click.2", isInserted: Binding(
            get: { appState.showMenuBarIcon },
            set: { newValue in
                guard newValue != appState.showMenuBarIcon else { return }
                Task { @MainActor in
                    appState.setShowMenuBarIcon(newValue)
                }
            }
        )) {
            MenuBarPanelView(state: appState, updateManager: updateManager)
                .onAppear {
                    wireDelegates()
                    updateManager.triggerStartupCheckIfNeeded()
                }
        }
        .menuBarExtraStyle(.window)
    }

    private func wireDelegates() {
        appDelegate.appState = appState
        appDelegate.serviceProvider.onReceiveFiles = { urls in
            appState.handleSystemServiceURLs(urls)
        }
        appState.onOpenFileInfoWindow = {
            openWindow(id: "file-info")
            NSApp.activate(ignoringOtherApps: true)
        }
        appState.onOpenSettingsWindow = {
            openWindow(id: "settings-main")
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
