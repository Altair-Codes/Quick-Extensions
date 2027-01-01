import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    @Environment(QuickSuiteThemeStore.self) private var themeStore
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var hoveredPreset: QuickThemePresetID?

    private let paletteColumns = [
        GridItem(.flexible(minimum: 220), spacing: 12),
        GridItem(.flexible(minimum: 220), spacing: 12),
    ]

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("设置")
                        .font(QuickDesignTokens.Typography.pageTitleFont)
                        .foregroundStyle(tokens.text)
                    Text("外观色板、应用入口、右键菜单形态、更新与系统权限")
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.secondaryText)
                }

                appearanceCard
                startupCard
                updateCard
                permissionsCard
                cloudTipCard
            }
            .padding(.horizontal, 24)
            .padding(.top, QuickDesignTokens.Geometry.titlebarHeight + 10)
            .padding(.bottom, 28)
        }
    }

    // MARK: - Appearance & Natural Palettes (2×2 Real Miniature UI Thumbnails)

    private var appearanceCard: some View {
        let modeBinding = Binding<QuickThemeMode>(
            get: { themeStore.mode },
            set: { themeStore.selectMode($0, origin: .top) }
        )

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("外观与主题", systemImage: "paintpalette")
                    .font(QuickDesignTokens.Typography.titleFont)
                    .lineLimit(1)
                Spacer()
                Text("\(themeStore.mode.title) · \(themeStore.presetID.title)")
                    .font(QuickDesignTokens.Typography.captionFont)
                    .foregroundStyle(tokens.secondaryText)
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("明暗模式")
                        .font(QuickDesignTokens.Typography.bodyMediumFont)
                    Text("也可在顶栏右上角单击太阳/月亮秒切，右键恢复跟随系统。")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer(minLength: 8)
                QuickSpringSegmentedPicker(
                    options: QuickThemeMode.allCases,
                    selection: modeBinding,
                    title: { $0.title },
                    systemImage: { $0.systemImage }
                )
            }

            LazyVGrid(columns: paletteColumns, spacing: 12) {
                ForEach(QuickThemePresetID.allCases) { preset in
                    paletteCard(preset)
                }
            }
        }
        .padding(16)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private func paletteCard(_ preset: QuickThemePresetID) -> some View {
        let isSelected = themeStore.presetID == preset
        let isHovered = hoveredPreset == preset
        let lightPalette = preset.designPalette(isDark: false)
        let darkPalette = preset.designPalette(isDark: true)
        let cardShape = RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)

        return Button {
            guard themeStore.presetID != preset else { return }
            if reduceMotion {
                themeStore.selectPreset(preset, origin: .center)
            } else {
                withAnimation(QuickDesignTokens.Springs.gentle.animation) {
                    themeStore.selectPreset(preset, origin: .center)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 1) {
                    miniWindowThumbnail(palette: lightPalette, label: "日")
                    miniWindowThumbnail(palette: darkPalette, label: "夜")
                }
                .frame(height: 82)
                .background(tokens.divider)
                .clipShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .strokeBorder(
                            isSelected ? tokens.accent.opacity(0.45) : tokens.borderControl,
                            lineWidth: 1
                        )
                )
                .saturation(isSelected ? 1.0 : (isHovered ? 0.96 : 0.84))

                HStack(spacing: 8) {
                    Circle()
                        .fill(lightPalette.accent)
                        .frame(width: 9, height: 9)
                        .overlay(
                            Circle().strokeBorder(Color.white.opacity(0.45), lineWidth: 0.75)
                        )
                    VStack(alignment: .leading, spacing: 1) {
                        Text(preset.title)
                            .font(QuickDesignTokens.Typography.bodyMediumFont.weight(.semibold))
                            .foregroundStyle(isSelected ? tokens.text : tokens.text.opacity(isHovered ? 0.94 : 0.78))
                        Text(preset.subtitle)
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                    }
                    Spacer()
                }
            }
            .padding(10)
            .opacity(isSelected ? 1.0 : (isHovered ? 0.93 : 0.76))
            .background(
                isSelected ? tokens.selectionBg : tokens.subtleControlBg.opacity(isHovered ? 0.95 : 0.72),
                in: cardShape
            )
            .overlay(
                cardShape.strokeBorder(
                    isSelected
                        ? tokens.accent
                        : (isHovered ? tokens.borderControl : tokens.borderHairline),
                    lineWidth: isSelected ? 2 : 1
                )
            )
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    ZStack {
                        Circle()
                            .fill(tokens.accent)
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .strokeBorder(tokens.elevatedSurface, lineWidth: 2)
                            )
                            .shadow(color: tokens.accent.opacity(tokens.isDark ? 0.42 : 0.28), radius: 5, x: 0, y: 2)
                        Image(systemName: "checkmark")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(tokens.onAccent)
                    }
                    .offset(x: -5, y: 5)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .scale(scale: 0.65).combined(with: .opacity)
                    )
                }
            }
            .shadow(
                color: isSelected ? tokens.accent.opacity(tokens.isDark ? 0.18 : 0.12) : .clear,
                radius: isSelected ? 10 : 0,
                x: 0,
                y: isSelected ? 3 : 0
            )
            .contentShape(cardShape)
        }
        .buttonStyle(PaletteCardButtonStyle(reduceMotion: reduceMotion))
        .onHover { hovering in
            if hovering {
                hoveredPreset = preset
            } else if hoveredPreset == preset {
                hoveredPreset = nil
            }
        }
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isHovered)
        .animation(QuickDesignTokens.Springs.bouncy.animation(reduceMotion: reduceMotion), value: isSelected)
        .accessibilityLabel("\(preset.title)，\(preset.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Authentic miniature UI window thumbnail with traffic lights, floating sidebar + 3pt selection bar, and elevated card.
    private func miniWindowThumbnail(palette: QuickDesignTokens.Palette, label: String) -> some View {
        ZStack(alignment: .topLeading) {
            palette.canvas

            RadialGradient(
                colors: [
                    palette.ambientPrimary.opacity(palette.ambientOpacityPrimary * 1.4),
                    .clear
                ],
                center: .topLeading,
                startRadius: 2,
                endRadius: 68
            )

            VStack(spacing: 4.5) {
                // Miniature 48pt-scaled top bar with macOS traffic lights & right glass capsule
                HStack(spacing: 0) {
                    HStack(spacing: 3) {
                        Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 4, height: 4)
                        Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 4, height: 4)
                        Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25)).frame(width: 4, height: 4)
                    }
                    Spacer(minLength: 4)
                    Capsule()
                        .fill(palette.elevated.opacity(palette.isDark ? 0.85 : 0.94))
                        .overlay(Capsule().strokeBorder(palette.borderHairline, lineWidth: 0.5))
                        .frame(width: 18, height: 7)
                }
                .padding(.horizontal, 7)
                .padding(.top, 5.5)

                // Miniature floating sidebar + elevated card content area
                HStack(spacing: 6) {
                    // Mini floating sidebar with unified 12% fill + left vertical accent bar
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 1, style: .continuous)
                                .fill(palette.selectionIndicator)
                                .frame(width: 2, height: 8)
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(palette.selectionFg)
                                .frame(maxWidth: .infinity)
                                .frame(height: 3)
                                .padding(.trailing, 4)
                        }
                        .padding(.horizontal, 3)
                        .padding(.vertical, 2.5)
                        .background(palette.selectionBg, in: RoundedRectangle(cornerRadius: 3.5, style: .continuous))

                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(palette.textSecondary.opacity(0.45))
                            .frame(width: 24, height: 2.5)
                            .padding(.leading, 6)

                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(palette.textSecondary.opacity(0.32))
                            .frame(width: 28, height: 2.5)
                            .padding(.leading, 6)

                        Spacer(minLength: 0)
                    }
                    .padding(3.5)
                    .frame(width: 44)
                    .frame(maxHeight: .infinity)
                    .background(palette.sidebar, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(palette.borderHairline, lineWidth: 0.5)
                    )

                    // Mini elevated content canvas with health bar + elevated card
                    VStack(alignment: .leading, spacing: 4.5) {
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(palette.text.opacity(0.86))
                            .frame(width: 38, height: 4)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(palette.semantic.success.fg)
                                    .frame(width: 3.5, height: 3.5)
                                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                    .fill(palette.text.opacity(0.60))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 3)
                                    .padding(.trailing, 18)
                            }
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(palette.muted.opacity(0.50))
                                .frame(maxWidth: .infinity)
                                .frame(height: 2.5)
                                .padding(.trailing, 8)
                            HStack(spacing: 5) {
                                Capsule()
                                    .fill(palette.accent)
                                    .frame(width: 24, height: 6)
                                Capsule()
                                    .fill(palette.surface)
                                    .frame(width: 20, height: 6)
                                Spacer(minLength: 0)
                            }
                            .padding(.top, 1)
                        }
                        .padding(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.elevated, in: RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .strokeBorder(palette.borderHairline, lineWidth: 0.5)
                        )

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 5.5)
            }

            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(palette.textSecondary.opacity(0.75))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 5)
                .padding(.bottom, 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Startup, Display Entry Points & Scope

    private var startupCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("显示入口、启动与作用范围", systemImage: "gearshape")
                    .font(QuickDesignTokens.Typography.titleFont)
                    .lineLimit(1)
                Spacer()
                Text(state.settings.general.scopeMode.displayTitle)
                    .font(QuickDesignTokens.Typography.captionFont)
                    .foregroundStyle(tokens.secondaryText)
            }

            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 12) {
                GridRow {
                    Toggle("在程序坞（Dock）显示图标", isOn: Binding(
                        get: { state.showInDock },
                        set: { state.setShowInDock($0) }
                    ))
                    .toggleStyle(.switch)

                    HStack(spacing: 8) {
                        Text("界面语言")
                            .font(QuickDesignTokens.Typography.bodyFont)
                            .foregroundStyle(tokens.secondaryText)
                            .frame(width: QuickDesignTokens.Geometry.formLabelWidth - 20, alignment: .leading)
                        Picker("语言", selection: Binding(
                            get: { state.settings.general.language },
                            set: { state.settings.general.language = $0; state.persistSettings() }
                        )) {
                            ForEach(LanguageMode.allCases, id: \.self) { mode in
                                Text(mode.displayTitle).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 168)
                    }
                }

                GridRow {
                    Toggle("在顶部菜单栏显示图标", isOn: Binding(
                        get: { state.showMenuBarIcon },
                        set: { state.setShowMenuBarIcon($0) }
                    ))
                    .toggleStyle(.switch)

                    HStack(spacing: 8) {
                        Text("作用范围")
                            .font(QuickDesignTokens.Typography.bodyFont)
                            .foregroundStyle(tokens.secondaryText)
                            .frame(width: QuickDesignTokens.Geometry.formLabelWidth - 20, alignment: .leading)
                        Picker("使用范围", selection: Binding(
                            get: { state.settings.general.scopeMode },
                            set: { state.settings.general.scopeMode = $0; state.persistSettings() }
                        )) {
                            ForEach(ScopeMode.allCases, id: \.self) { mode in
                                Text(mode.displayTitle).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 168)
                    }
                }

                GridRow {
                    Toggle("开机自动启动", isOn: Binding(
                        get: { state.settings.general.launchAtLogin },
                        set: { state.setLaunchAtLogin($0) }
                    ))
                    .toggleStyle(.switch)

                    Color.clear
                        .frame(width: 244, height: 1)
                }
            }
            .font(QuickDesignTokens.Typography.bodyFont)

            if !state.showInDock && !state.showMenuBarIcon {
                Label(
                    "程序坞与顶部菜单栏均已隐藏：后续可从 Spotlight、应用程序文件夹或 Finder 右键重新打开主控制台。",
                    systemImage: "info.circle"
                )
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.statusWarningFg)
            }

            Rectangle().fill(tokens.divider).frame(height: 1)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("右键菜单显示方式")
                        .font(QuickDesignTokens.Typography.bodyMediumFont)
                    Text(state.settings.general.menuDisplayStyle.summaryText)
                        .font(QuickDesignTokens.Typography.captionFont)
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
                        .font(QuickDesignTokens.Typography.bodyMediumFont)
                    Text("导出时自动脱敏本机私有自定义范围、导入模板与本地图标路径。")
                        .font(QuickDesignTokens.Typography.captionFont)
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
                        .font(QuickDesignTokens.Typography.bodyMediumFont)
                    Spacer()
                    Button("添加目录…") {
                        state.addCustomScopeFolder()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                }

                if state.settings.general.customScopePaths.isEmpty {
                    Text("当前未添加自定义目录，Finder 右键菜单暂不会出现在文件夹中。")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.statusWarningFg)
                } else {
                    ForEach(state.settings.general.customScopePaths, id: \.self) { path in
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(tokens.accent)
                            Text(path)
                                .font(QuickDesignTokens.Typography.monoFont)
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
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    // MARK: - In-App Updates

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("应用内更新（GitHub Releases）", systemImage: "arrow.down.circle")
                    .font(QuickDesignTokens.Typography.titleFont)
                    .lineLimit(1)
                Spacer()
                Text("v\(updateManager.currentVersion) (Build \(updateManager.currentBuild) · \(updateManager.currentArch))")
                    .font(QuickDesignTokens.Typography.monoFont)
                    .monospacedDigit()
                    .foregroundStyle(tokens.secondaryText)
            }

            Text("更新源：https://github.com/\(UpdateConstants.repositoryOwner)/\(UpdateConstants.repositoryName)/releases")
                .font(QuickDesignTokens.Typography.monoFont)
                .foregroundStyle(tokens.secondaryText)

            switch updateManager.phase {
            case .idle:
                if let checked = updateManager.lastCheckedAt {
                    Text("上次检查：\(checked.formatted(date: .abbreviated, time: .shortened))")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
                }
            case .checking:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在拉取最新 update-manifest.json …")
                        .font(QuickDesignTokens.Typography.bodyFont)
                }
            case let .upToDate(ver):
                Label("当前已安装最新版本（v\(ver)）。", systemImage: "checkmark.seal.fill")
                    .font(QuickDesignTokens.Typography.bodyFont)
                    .monospacedDigit()
                    .foregroundStyle(tokens.statusSuccessFg)
            case let .available(manifest, asset):
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        StatusPill(text: "发现新版本", tone: .ice)
                        Text("v\(manifest.version) (Build \(manifest.build)) · \(ByteCountFormatter.string(fromByteCount: Int64(asset.sizeBytes), countStyle: .file))")
                            .font(QuickDesignTokens.Typography.bodyMediumFont.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(tokens.accent)
                    }
                    if !manifest.releaseNotes.isEmpty {
                        Text(manifest.releaseNotes)
                            .font(QuickDesignTokens.Typography.captionFont)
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
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .monospacedDigit()
                }
            case .verifying:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在校验 SHA-256 与代码签名…")
                        .font(QuickDesignTokens.Typography.bodyFont)
                }
            case .installing:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在原子替换并重启…")
                        .font(QuickDesignTokens.Typography.bodyFont)
                }
            case let .failed(msg):
                HStack(spacing: 8) {
                    StatusPill(text: "更新失败", tone: .red)
                    Text(msg)
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.statusDangerFg)
                }
            }

            HStack {
                Toggle("启动时自动检查更新", isOn: $updateManager.autoCheckOnLaunch)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .font(QuickDesignTokens.Typography.bodyFont)
                Spacer()
                Button("检查更新") {
                    Task { await updateManager.checkForUpdates(silent: false) }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(updateManager.phase.isBusy)
            }
        }
        .padding(16)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    // MARK: - Permissions & Core Info

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("系统权限与 Rust 安全核心", systemImage: "key")
                    .font(QuickDesignTokens.Typography.titleFont)
                    .lineLimit(1)
                Spacer()
                Text(state.rustVersionText)
                    .font(QuickDesignTokens.Typography.monoFont)
                    .monospacedDigit()
                    .foregroundStyle(tokens.secondaryText)
            }

            Text("对「废纸篓」、外置卷或受系统保护目录执行彻底删除、写入权限变更或换标时，若系统提示权限不足，可按需开启「完全磁盘访问权限」。")
                .font(QuickDesignTokens.Typography.bodyFont)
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
        .padding(16)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var cloudTipCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("桌面、iCloud 与 OneDrive 使用说明", systemImage: "icloud")
                .font(QuickDesignTokens.Typography.titleFont)
                .lineLimit(1)
            Text("Apple 的 Finder Sync 扩展在 iCloud Drive、OneDrive 等同步盘目录中可能被其它同步扩展接管右键菜单。遇到此类目录时，可使用 Finder「服务 → 用快捷扩展打开…」或右上角菜单栏图标快捷执行。")
                .font(QuickDesignTokens.Typography.bodyFont)
                .foregroundStyle(tokens.secondaryText)
        }
        .padding(16)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }
}

private struct PaletteCardButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1.0)
            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
