import SwiftUI

struct MenuBarPanelView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager
    @Environment(\.openWindow) private var openWindow
    @State private var searchQuery: String = ""

    private struct ManualShortcut: Identifiable {
        let id: String
        let title: String
        let command: ExtensionCommandKind
        let payloadId: String?
        let extraParam: String?
    }

    private static let manualShortcuts: [ManualShortcut] = [
        ManualShortcut(id: "copyPath", title: "选择目标并拷贝路径…", command: .copyPath, payloadId: nil, extraParam: nil),
        ManualShortcut(id: "terminal", title: "选择文件夹并在终端打开…", command: .openApp, payloadId: nil, extraParam: "/System/Applications/Utilities/Terminal.app"),
        ManualShortcut(id: "newMd", title: "选择文件夹并新建 Markdown…", command: .createNewFile, payloadId: "tpl.md", extraParam: nil),
        ManualShortcut(id: "fileInfo", title: "选择目标查看文件信息…", command: .fileInfo, payloadId: nil, extraParam: nil),
    ]

    private var filteredFavorites: [FolderShortcutItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = state.settings.favorites.items
        if q.isEmpty {
            return Array(base.prefix(6))
        }
        return base.filter {
            $0.displayName.lowercased().contains(q) || $0.path.lowercased().contains(q)
        }
    }

    private var filteredManualShortcuts: [ManualShortcut] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty {
            return Self.manualShortcuts
        }
        return Self.manualShortcuts.filter { $0.title.lowercased().contains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "cursorarrow.click.2")
                    .foregroundStyle(.cyan)
                Text("快捷扩展 · Quick-Extensions")
                    .font(.headline)
                Spacer()
                Text("v\(updateManager.currentVersion)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            TextField("搜索常用目录或快捷动作…", text: $searchQuery)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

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

            if state.settings.favorites.enabled, !filteredFavorites.isEmpty {
                Divider()
                Text("常用目录")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(filteredFavorites) { fav in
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

            if !filteredManualShortcuts.isEmpty {
                Divider()
                Text("快捷手选执行")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(filteredManualShortcuts) { shortcut in
                    Button(shortcut.title) {
                        state.runManualCommand(
                            shortcut.command,
                            payloadId: shortcut.payloadId,
                            extraParam: shortcut.extraParam
                        )
                    }
                }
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
