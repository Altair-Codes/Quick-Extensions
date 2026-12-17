import SwiftUI

struct MenuBarPanelView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "cursorarrow.click.2")
                    .foregroundStyle(.cyan)
                Text("霜键 · FrostClick")
                    .font(.headline)
                Spacer()
                Text("v\(updateManager.currentVersion)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            if case let .available(manifest, _) = updateManager.phase {
                Button {
                    state.selectedSection = .settings
                    openWindow(id: "settings-main")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("发现新版本 v\(manifest.version)，点击应用内更新", systemImage: "arrow.down.circle.fill")
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)
            }

            if state.settings.favorites.enabled, !state.settings.favorites.items.isEmpty {
                Divider()
                Text("常用目录")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(state.settings.favorites.items.prefix(6)) { fav in
                    Button {
                        state.openFavoriteInFinder(fav)
                    } label: {
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.cyan)
                            Text(fav.displayName)
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()
            Text("快捷手选执行")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("选择目标并拷贝路径…") {
                state.runManualCommand(.copyPath)
            }
            Button("选择文件夹并在终端打开…") {
                state.runManualCommand(.openApp, extraParam: "/System/Applications/Utilities/Terminal.app")
            }
            Button("选择文件夹并新建 Markdown…") {
                state.runManualCommand(.createNewFile, payloadId: "tpl.md")
            }
            Button("选择目标查看文件信息…") {
                state.runManualCommand(.fileInfo)
            }

            Divider()

            HStack {
                Button("设置…") {
                    openWindow(id: "settings-main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Button("检查更新") {
                    state.selectedSection = .settings
                    openWindow(id: "settings-main")
                    NSApp.activate(ignoringOtherApps: true)
                    Task {
                        await updateManager.checkForUpdates(silent: false)
                    }
                }
                Spacer()
                Button("退出") {
                    NSApp.terminate(nil)
                }
            }
        }
        .padding(14)
        .frame(width: 300)
    }
}
