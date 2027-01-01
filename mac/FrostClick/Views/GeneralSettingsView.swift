import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    @Environment(QuickSuiteThemeStore.self) private var themeStore
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let paletteColumns = [
        GridItem(.flexible(minimum: 220), spacing: 10),
        GridItem(.flexible(minimum: 220), spacing: 10),
    ]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("设置")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(tokens.text)

                appearanceCard
                startupCard
                updateCard
                permissionsCard
                cloudTipCard
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var appearanceCard: some View {
        @Bindable var bindableTheme = themeStore
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("外观与主题", systemImage: "paintpalette")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(
                    text: "\(themeStore.mode.title) · \(themeStore.presetID.title)",
                    tone: .ice
                )
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("明暗模式")
                        .font(.subheadline.weight(.medium))
                    Text("也可在顶栏右上角单击太阳/月亮秒切，右键恢复跟随系统。")
                        .font(.caption)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer(minLength: 8)
                QuickSpringSegmentedPicker(
                    options: QuickThemeMode.allCases,
                    selection: $bindableTheme.mode,
                    title: { $0.title },
                    systemImage: { $0.systemImage }
                )
            }

            LazyVGrid(columns: paletteColumns, spacing: 10) {
                ForEach(QuickThemePresetID.allCases) { preset in
                    paletteCard(preset)
                }
            }
        }
        .padding(15)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private func paletteCard(_ preset: QuickThemePresetID) -> some View {
        let isSelected = themeStore.presetID == preset
        let light = preset.palette.light
        let dark = preset.palette.dark

        return Button {
            if themeStore.presetID != preset {
                if reduceMotion {
                    themeStore.presetID = preset
                } else {
                    withAnimation(.spring(duration: 0.35, bounce: 0.14)) {
                        themeStore.presetID = preset
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 0) {
                    miniThemeSwatch(colorSet: light, label: "日")
                    miniThemeSwatch(colorSet: dark, label: "夜")
                }
                .frame(height: 54)
                .clipShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .strokeBorder(tokens.glassBorder, lineWidth: 1)
                )

                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(preset.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(tokens.text)
                        Text(preset.subtitle)
                            .font(.caption2)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isSelected ? tokens.accent : tokens.tertiaryText)
                }
            }
            .padding(8)
            .background(
                isSelected ? tokens.accentSoftBg : tokens.subtleControlBg,
                in: RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)
                    .strokeBorder(
                        isSelected ? tokens.accent : tokens.glassBorder,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous))
        }
        .buttonStyle(PaletteCardButtonStyle(reduceMotion: reduceMotion))
        .accessibilityLabel("\(preset.title)，\(preset.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func miniThemeSwatch(colorSet: QuickThemeColorSet, label: String) -> some View {
        ZStack(alignment: .topLeading) {
            colorSet.canvasRGB.color()

            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(colorSet.surfaceRGB.color())
                    .frame(width: 28)
                    .overlay(alignment: .topLeading) {
                        Circle()
                            .fill(colorSet.accentRGB.color())
                            .frame(width: 7, height: 7)
                            .padding(5)
                    }

                VStack(alignment: .leading, spacing: 4) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(colorSet.textRGB.color(opacity: 0.85))
                        .frame(width: 44, height: 5)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(colorSet.textRGB.color(opacity: 0.35))
                        .frame(width: 62, height: 4)
                    HStack(spacing: 4) {
                        Capsule()
                            .fill(colorSet.accentRGB.color())
                            .frame(width: 24, height: 7)
                        Capsule()
                            .fill(colorSet.surfaceRGB.color())
                            .frame(width: 20, height: 7)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(7)

            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(colorSet.textRGB.color(opacity: 0.55))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 5)
                .padding(.bottom, 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                .foregroundStyle(tokens.secondaryText)
            }

            Rectangle().fill(tokens.divider).frame(height: 1)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("右键菜单显示方式")
                        .font(.subheadline.weight(.medium))
                    Text(state.settings.general.menuDisplayStyle.summaryText)
                        .font(.caption)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer(minLength: 8)
                QuickSpringSegmentedPicker(
                    options: ContextMenuDisplayStyle.allCases,
                    selection: Binding(
                        get: { state.settings.general.menuDisplayStyle },
                        set: {
                            state.settings.general.menuDisplayStyle = $0
                            state.persistSettings()
                        }
                    ),
                    title: { $0.displayTitle },
                    systemImage: { $0.systemImage }
                )
            }

            Rectangle().fill(tokens.divider).frame(height: 1)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("配置备份与迁移")
                        .font(.subheadline.weight(.medium))
                    Text("导出时自动脱敏本机私有自定义范围、导入模板与本地图标路径。")
                        .font(.caption)
                        .foregroundStyle(tokens.secondaryText)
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
                Rectangle().fill(tokens.divider).frame(height: 1)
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
                        .foregroundStyle(tokens.secondaryText)
                } else {
                    ForEach(state.settings.general.customScopePaths, id: \.self) { path in
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(tokens.accent)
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
        .frostGlassCard(cornerRadius: QuickRadii.panel)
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
                .foregroundStyle(tokens.secondaryText)

            switch updateManager.phase {
            case .idle:
                if let checked = updateManager.lastCheckedAt {
                    Text("上次检查：\(checked.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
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
                    .monospacedDigit()
                    .foregroundStyle(tokens.statusSuccessFg)
            case let .available(manifest, asset):
                VStack(alignment: .leading, spacing: 8) {
                    Text("发现新版本 v\(manifest.version) (Build \(manifest.build)) · \(ByteCountFormatter.string(fromByteCount: Int64(asset.sizeBytes), countStyle: .file))")
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(tokens.accent)
                    if !manifest.releaseNotes.isEmpty {
                        Text(manifest.releaseNotes)
                            .font(.caption)
                            .foregroundStyle(tokens.secondaryText)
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
                        .monospacedDigit()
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
                    .foregroundStyle(tokens.statusDangerFg)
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
        .frostGlassCard(cornerRadius: QuickRadii.panel)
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
                .foregroundStyle(tokens.secondaryText)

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
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var cloudTipCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("桌面、iCloud 与 OneDrive 使用说明", systemImage: "icloud")
                .font(.headline)
                .lineLimit(1)
            Text("Apple 的 Finder Sync 扩展在 iCloud Drive、OneDrive 等同步盘目录中可能被其它同步扩展接管右键菜单。遇到此类目录时，可使用 Finder「服务 → 用快捷扩展打开…」或右上角菜单栏图标快捷执行。")
                .font(.callout)
                .foregroundStyle(tokens.secondaryText)
        }
        .padding(15)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }
}

private struct PaletteCardButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1.0)
            .animation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0.15), value: configuration.isPressed)
    }
}
