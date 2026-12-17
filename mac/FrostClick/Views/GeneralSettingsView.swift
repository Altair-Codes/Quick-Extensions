import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: FrostClickAppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                startupCard
                integrationCard
                cloudTipCard
                permissionsCard
            }
            .padding(20)
        }
    }

    private var startupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("启动与显示", systemImage: "paperplane.fill")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
                GridRow {
                    Toggle("显示菜单栏图标", isOn: Binding(
                        get: { state.settings.general.showMenuBarIcon },
                        set: { state.settings.general.showMenuBarIcon = $0; state.persistSettings() }
                    ))
                    Picker("语言", selection: Binding(
                        get: { state.settings.general.language },
                        set: { state.settings.general.language = $0; state.persistSettings() }
                    )) {
                        ForEach(LanguageMode.allCases, id: \.self) { mode in
                            Text(mode.displayTitle).tag(mode)
                        }
                    }
                    .frame(width: 220)
                }

                GridRow {
                    Toggle("开机自动启动", isOn: Binding(
                        get: { state.settings.general.launchAtLogin },
                        set: { state.setLaunchAtLogin($0) }
                    ))
                    Picker("使用范围", selection: Binding(
                        get: { state.settings.general.scopeMode },
                        set: { state.settings.general.scopeMode = $0; state.persistSettings() }
                    )) {
                        ForEach(ScopeMode.allCases, id: \.self) { mode in
                            Text(mode.displayTitle).tag(mode)
                        }
                    }
                    .frame(width: 220)
                }
            }

            Toggle("将全部右键动作精简收纳到「霜键」子菜单中", isOn: Binding(
                get: { state.settings.general.compactAllIntoSubmenu },
                set: { state.settings.general.compactAllIntoSubmenu = $0; state.persistSettings() }
            ))

            if state.settings.general.scopeMode == .customOnly {
                Divider()
                HStack {
                    Text("自定义作用目录")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Button("添加目录…") {
                        state.addCustomScopeFolder()
                    }
                    .buttonStyle(.bordered)
                }

                if state.settings.general.customScopePaths.isEmpty {
                    Text("当前未添加自定义目录，Finder 右键菜单暂不会出现在文件夹中。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(state.settings.general.customScopePaths, id: \.self) { path in
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.cyan)
                            Text(path)
                                .font(.callout.monospaced())
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Button("移除", role: .destructive) {
                                state.settings.general.customScopePaths.removeAll { $0 == path }
                                state.persistSettings()
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var integrationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Finder 扩展与配置同步", systemImage: "puzzlepiece.extension.fill")
                    .font(.headline)
                Spacer()
                Button("刷新状态") {
                    state.refreshIntegrationStatus()
                }
                .buttonStyle(.bordered)
            }

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                GridRow {
                    Text("Finder Sync 扩展")
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Label(
                            state.extensionEnabled == true ? "已启用" : "未启用（请在系统设置勾选霜键）",
                            systemImage: state.extensionEnabled == true ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
                        )
                        .foregroundStyle(state.extensionEnabled == true ? .green : .orange)
                        Button("打开扩展设置…") {
                            state.openExtensionSettings()
                        }
                        .buttonStyle(.link)
                    }
                }

                GridRow {
                    Text("共享配置存储")
                        .foregroundStyle(.secondary)
                    switch state.containerResolution {
                    case let .appGroup(url):
                        Label("App Group 已就绪（\(url.lastPathComponent)）", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case let .applicationSupport(url):
                        Label("共享目录已就绪（\(url.path)）", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case let .unavailable(reason):
                        Label("不可用：\(reason)", systemImage: "xmark.octagon.fill")
                            .foregroundStyle(.red)
                    }
                }

                GridRow {
                    Text("Rust 核心引擎")
                        .foregroundStyle(.secondary)
                    Text(state.rustVersionText)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var cloudTipCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("在桌面、iCloud 或 OneDrive 文件夹中使用说明", systemImage: "icloud.fill")
                .font(.headline)
            Text("Apple 的 Finder Sync 扩展在 iCloud Drive、OneDrive 等同步盘目录中可能被系统其它同步扩展接管右键菜单。若某目录未显示霜键直接右键，可通过 Finder「服务 → 用霜键打开…」或右上角霜键菜单栏图标快捷执行动作，我们严格遵守系统规则、绝不注入 Finder 或模拟按键。")
                .font(.callout)
                .foregroundStyle(.secondary)

            if !state.serviceReceivedURLs.isEmpty {
                Divider()
                Text("最近从「服务」收到 \(state.serviceReceivedURLs.count) 项：\(state.serviceReceivedURLs.map(\.lastPathComponent).joined(separator: "、"))")
                    .font(.caption)
                    .foregroundStyle(.cyan)
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("系统权限与目录访问", systemImage: "key.fill")
                .font(.headline)
            Text("对「废纸篓」、外置加密卷或受系统保护的文件夹执行删除、写入权限变更或改图标时，若系统弹出拒绝提示，可在系统设置中为 FrostClick 开启「完全磁盘访问权限」或单独授权。")
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("打开完全磁盘访问权限设置…") {
                    state.openFullDiskAccessSettings()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .frostGlassCard()
    }
}
