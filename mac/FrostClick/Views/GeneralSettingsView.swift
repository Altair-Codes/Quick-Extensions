import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("设置")
                    .font(.largeTitle.weight(.bold))

                startupCard
                updateCard
                permissionsCard
                cloudTipCard
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
        }
        .scrollIndicators(.hidden)
    }

    private var startupCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("启动、显示与作用范围", systemImage: "gearshape")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(text: state.settings.general.scopeMode.displayTitle, tone: .ice)
            }

            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 12) {
                GridRow {
                    Toggle("在程序坞（Dock）显示图标", isOn: Binding(
                        get: { state.showInDock },
                        set: { state.setShowInDock($0) }
                    ))
                    .toggleStyle(.switch)

                    Picker("语言", selection: Binding(
                        get: { state.settings.general.language },
                        set: { state.settings.general.language = $0; state.persistSettings() }
                    )) {
                        ForEach(LanguageMode.allCases, id: \.self) { mode in
                            Text(mode.displayTitle).tag(mode)
                        }
                    }
                    .frame(width: 230)
                }

                GridRow {
                    Toggle("在顶部菜单栏显示图标", isOn: Binding(
                        get: { state.showMenuBarIcon },
                        set: { state.setShowMenuBarIcon($0) }
                    ))
                    .toggleStyle(.switch)

                    Picker("使用范围", selection: Binding(
                        get: { state.settings.general.scopeMode },
                        set: { state.settings.general.scopeMode = $0; state.persistSettings() }
                    )) {
                        ForEach(ScopeMode.allCases, id: \.self) { mode in
                            Text(mode.displayTitle).tag(mode)
                        }
                    }
                    .frame(width: 230)
                }

                GridRow {
                    Toggle("开机自动启动", isOn: Binding(
                        get: { state.settings.general.launchAtLogin },
                        set: { state.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch)

                    Color.clear
                        .frame(width: 230, height: 1)
                }
            }

            if !state.showInDock && !state.showMenuBarIcon {
                Label(
                    "程序坞与顶部菜单栏均已隐藏：后续可从 Spotlight、应用程序文件夹或 Finder 右键重新打开主控制台。",
                    systemImage: "info.circle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Toggle("将全部右键动作精简收纳到「快捷扩展」子菜单中", isOn: Binding(
                get: { state.settings.general.compactAllIntoSubmenu },
                set: { state.settings.general.compactAllIntoSubmenu = $0; state.persistSettings() }
            ))
            .toggleStyle(.switch)

            Divider()

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("配置备份与迁移")
                        .font(.subheadline.weight(.medium))
                    Text("导出时自动脱敏本机私有自定义范围、导入模板与本地图标路径。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("导出配置（脱敏）…") {
                    state.exportSettingsJSON()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                Button("导入配置…") {
                    state.importSettingsJSON()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }

            if state.settings.general.scopeMode == .customOnly {
                Divider()
                HStack {
                    Text("自定义作用目录")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Button("添加目录…") {
                        state.addCustomScopeFolder()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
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
        .padding(15)
        .frostGlassCard()
    }

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("应用内更新（GitHub Releases）", systemImage: "arrow.down.circle")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(
                    text: "v\(updateManager.currentVersion) (Build \(updateManager.currentBuild) · \(updateManager.currentArch))",
                    tone: .neutral
                )
            }

            Text("更新源：https://github.com/\(UpdateConstants.repositoryOwner)/\(UpdateConstants.repositoryName)/releases")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)

            switch updateManager.phase {
            case .idle:
                if let checked = updateManager.lastCheckedAt {
                    Text("上次检查：\(checked.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .checking:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在拉取最新 update-manifest.json …")
                        .font(.callout)
                }
            case let .upToDate(ver):
                Label("当前已安装最新版本（v\(ver)）。", systemImage: "checkmark.seal.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
            case let .available(manifest, asset):
                VStack(alignment: .leading, spacing: 8) {
                    Text("发现新版本 v\(manifest.version) (Build \(manifest.build)) · \(ByteCountFormatter.string(fromByteCount: Int64(asset.sizeBytes), countStyle: .file))")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.cyan)
                    if !manifest.releaseNotes.isEmpty {
                        Text(manifest.releaseNotes)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        Button("立即下载更新并重启") {
                            Task { await updateManager.downloadAndInstallUpdate() }
                        }
                        .buttonStyle(FrostPrimaryPillButtonStyle())
                        Button("在浏览器查看 Releases") {
                            updateManager.openReleasesPage()
                        }
                        .buttonStyle(FrostSecondaryPillButtonStyle())
                    }
                }
            case let .downloading(progress):
                ProgressView(value: progress) {
                    Text("正在下载更新包：\(Int(progress * 100))%")
                        .font(.callout)
                }
            case .verifying:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在校验 SHA-256 与代码签名…")
                }
            case .installing:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在原子替换并重启…")
                }
            case let .failed(msg):
                Label(msg, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            HStack {
                Toggle("启动时自动检查更新", isOn: $updateManager.autoCheckOnLaunch)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Button("检查更新") {
                    Task { await updateManager.checkForUpdates(silent: false) }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(updateManager.phase.isBusy)
            }
        }
        .padding(15)
        .frostGlassCard()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("系统权限与 Rust 安全核心", systemImage: "key")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(text: state.rustVersionText, tone: .neutral)
            }

            Text("对「废纸篓」、外置卷或受系统保护目录执行彻底删除、写入权限变更或换标时，若系统提示权限不足，可按需开启「完全磁盘访问权限」。")
                .font(.callout)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button("打开系统扩展设置…") {
                    state.openExtensionSettings()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())

                Button("打开完全磁盘访问权限…") {
                    state.openFullDiskAccessSettings()
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())

                Spacer()
            }
        }
        .padding(15)
        .frostGlassCard()
    }

    private var cloudTipCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("桌面、iCloud 与 OneDrive 使用说明", systemImage: "icloud")
                .font(.headline)
                .lineLimit(1)
            Text("Apple 的 Finder Sync 扩展在 iCloud Drive、OneDrive 等同步盘目录中可能被其它同步扩展接管右键菜单。遇到此类目录时，可使用 Finder「服务 → 用快捷扩展打开…」或右上角菜单栏图标快捷执行。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(15)
        .frostGlassCard()
    }
}
