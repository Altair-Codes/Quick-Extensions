import SwiftUI

@main
struct FrostClickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = FrostClickAppState()
    @State private var updateManager = AppUpdateManager()
    @State private var themeStore = QuickSuiteThemeStore()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("快捷扩展 · QuickExtensions", id: "settings-main") {
            QuickSuiteThemedRoot(themeStore: themeStore) {
                MainSettingsView(state: appState, updateManager: updateManager)
                    .frame(minWidth: 960, minHeight: 640)
                    .background(
                        MainWindowConfigurator(
                            defaultSize: CGSize(width: 1080, height: 720),
                            minSize: CGSize(width: 960, height: 640),
                            transparentTitleBar48pt: true,
                            appearance: themeStore.nsAppearance
                        )
                    )
                    .onAppear {
                        wireDelegates()
                        updateManager.triggerStartupCheckIfNeeded()
                        if appDelegate.shouldSuppressInitialMainWindow {
                            appDelegate.hideAutoOpenedMainWindowIfNeeded()
                        }
                    }
            }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 720)
        .windowResizability(.contentMinSize)
        .handlesExternalEvents(matching: Set<String>())

        Window("文件信息 · QuickExtensions", id: "file-info") {
            QuickSuiteThemedRoot(themeStore: themeStore) {
                FileInfoWindowView(items: appState.fileInfoItems)
                    .background(WindowAppearanceSync(appearance: themeStore.nsAppearance))
            }
        }
        .defaultSize(width: 520, height: 400)
        .handlesExternalEvents(matching: Set<String>())

        Window("快捷动作 · QuickExtensions", id: "quick-actions") {
            QuickSuiteThemedRoot(themeStore: themeStore) {
                QuickActionSheetView(state: appState)
                    .background(WindowAppearanceSync(appearance: themeStore.nsAppearance))
            }
        }
        .defaultSize(width: 640, height: 500)
        .handlesExternalEvents(matching: Set<String>())

        MenuBarExtra("快捷扩展", systemImage: "cursorarrow.click.2", isInserted: Binding(
            get: { appState.showMenuBarIcon },
            set: { newValue in
                guard newValue != appState.showMenuBarIcon else { return }
                Task { @MainActor in
                    appState.setShowMenuBarIcon(newValue)
                }
            }
        )) {
            QuickSuiteThemedRoot(themeStore: themeStore) {
                MenuBarPanelView(state: appState, updateManager: updateManager)
                    .onAppear {
                        wireDelegates()
                        updateManager.triggerStartupCheckIfNeeded()
                    }
            }
        }
        .menuBarExtraStyle(.window)
        .commands {
            CommandGroup(after: .appSettings) {
                Button("打开设置页") {
                    appDelegate.allowMainWindowPresentation()
                    appState.selectedSection = .settings
                    openWindow(id: "settings-main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandMenu("视图跳转") {
                Button("概览") { switchSection(.overview) }
                    .keyboardShortcut("1", modifiers: .command)
                Button("右键动作") { switchSection(.actions) }
                    .keyboardShortcut("2", modifiers: .command)
                Button("新建模板") { switchSection(.templates) }
                    .keyboardShortcut("3", modifiers: .command)
                Button("目录直达") { switchSection(.folders) }
                    .keyboardShortcut("4", modifiers: .command)
                Button("图标工坊") { switchSection(.icons) }
                    .keyboardShortcut("5", modifiers: .command)
                Button("设置") { switchSection(.settings) }
                    .keyboardShortcut("6", modifiers: .command)
            }
        }
    }

    private func switchSection(_ section: SettingsSection) {
        appDelegate.allowMainWindowPresentation()
        appState.selectedSection = section
        openWindow(id: "settings-main")
        NSApp.activate(ignoringOtherApps: true)
    }

    private func wireDelegates() {
        appDelegate.attach(appState: appState)
        appDelegate.serviceProvider.onReceiveFiles = { urls in
            appState.handleSystemServiceURLs(urls)
        }
        appState.onOpenFileInfoWindow = {
            openWindow(id: "file-info")
            NSApp.activate(ignoringOtherApps: true)
        }
        appState.onOpenSettingsWindow = {
            appDelegate.allowMainWindowPresentation()
            openWindow(id: "settings-main")
            NSApp.activate(ignoringOtherApps: true)
        }
        appState.onOpenQuickActionWindow = {
            openWindow(id: "quick-actions")
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
