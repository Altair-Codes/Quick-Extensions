import SwiftUI

struct MenuBarPanelView: View {
    @Bindable var state: ProbeAppState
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
                    openWindow(id: "probe-console")
                    NSApp.activate(ignoringOtherApps: true)
                } label: {
                    Label("发现新版本 v\(manifest.version)，点击应用内更新", systemImage: "arrow.down.circle.fill")
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)
            }

            Divider()

            Text("快捷手选动作（无 Finder 上下文回退）")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("选择目标并复制路径…") {
                state.pickManualTargetAndRun(actionId: "copy.path")
            }
            Button("选择文件夹并在终端打开…") {
                state.pickManualTargetAndRun(actionId: "open.terminal")
            }
            Button("选择文件夹并新建 Markdown…") {
                state.pickManualTargetAndRun(actionId: "new.md")
            }
            if let app = state.primaryApp {
                Button("选择目标并用 \(app.displayName) 打开…") {
                    state.pickManualTargetAndRun(actionId: "open.primaryApp")
                }
            }

            Divider()

            HStack {
                Button("控制台…") {
                    openWindow(id: "probe-console")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Button("检查更新") {
                    openWindow(id: "probe-console")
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
        .frame(width: 290)
    }
}
