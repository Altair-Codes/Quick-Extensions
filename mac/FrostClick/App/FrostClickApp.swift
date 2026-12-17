import SwiftUI

@main
struct FrostClickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = ProbeAppState()
    @State private var updateManager = AppUpdateManager()

    var body: some Scene {
        Window("霜键 · FrostClick 控制台", id: "probe-console") {
            ProbeConsoleView(state: appState, updateManager: updateManager)
                .frame(minWidth: 720, minHeight: 480)
                .onAppear {
                    appDelegate.appState = appState
                    appDelegate.serviceProvider.onReceiveFiles = { urls in
                        appState.handleSystemServiceURLs(urls)
                    }
                    updateManager.triggerStartupCheckIfNeeded()
                }
                .onOpenURL { url in
                    appState.handleHandoffURL(url)
                }
        }
        .defaultSize(width: 960, height: 640)

        MenuBarExtra("霜键", systemImage: "cursorarrow.click.2") {
            MenuBarPanelView(state: appState, updateManager: updateManager)
                .onAppear {
                    updateManager.triggerStartupCheckIfNeeded()
                }
        }
        .menuBarExtraStyle(.window)
    }
}
