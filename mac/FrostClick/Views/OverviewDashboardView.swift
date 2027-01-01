import SwiftUI

struct OverviewDashboardView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var hasAppeared = false
    @State private var isHealthDetailsExpanded = false

    private let primaryColumns = [
        GridItem(.flexible(minimum: 320), spacing: 14, alignment: .top),
        GridItem(.flexible(minimum: 320), spacing: 14, alignment: .top),
    ]

    private var healthReport: HealthDiagnosticsReport {
        state.healthReport
    }

    private var isUpdateFailed: Bool {
        if case .failed = updateManager.phase {
            return true
        }
        return false
    }

    private var hasHealthIssue: Bool {
        !healthReport.isAllHealthy
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 18) {
                headerRow

                compactHealthStatusBar
                    .modifier(StaggerRevealModifier(index: 0, appeared: hasAppeared, reduceMotion: reduceMotion))

                // Tier 1: High-frequency core workspaces
                VStack(alignment: .leading, spacing: 10) {
                    sectionEyebrow("高频工作区")

                    LazyVGrid(columns: primaryColumns, spacing: 14) {
                        primaryActionsEntryCard
                            .modifier(StaggerRevealModifier(index: 1, appeared: hasAppeared, reduceMotion: reduceMotion))

                        primaryTemplatesEntryCard
                            .modifier(StaggerRevealModifier(index: 2, appeared: hasAppeared, reduceMotion: reduceMotion))
                    }
                }

                // Tier 2: Secondary utilities
                VStack(alignment: .leading, spacing: 10) {
                    sectionEyebrow("目录与外观定制")

                    LazyVGrid(columns: primaryColumns, spacing: 14) {
                        secondaryFoldersEntryCard
                            .modifier(StaggerRevealModifier(index: 3, appeared: hasAppeared, reduceMotion: reduceMotion))

                        secondaryIconsEntryCard
                            .modifier(StaggerRevealModifier(index: 4, appeared: hasAppeared, reduceMotion: reduceMotion))
                    }
                }

                // Tier 3: Quiet runtime & update summary strip
                runtimeFooterStrip
                    .modifier(StaggerRevealModifier(index: 5, appeared: hasAppeared, reduceMotion: reduceMotion))
            }
            .padding(.horizontal, 24)
            .padding(.top, QuickDesignTokens.Geometry.titlebarHeight + 10)
            .padding(.bottom, 28)
        }
        .onAppear {
            if state.healthReport.items.isEmpty {
                state.refreshHealthDiagnostics(forceContainerProbe: false)
            }
            if hasHealthIssue {
                isHealthDetailsExpanded = true
            }
            if reduceMotion {
                hasAppeared = true
            } else if !hasAppeared {
                hasAppeared = true
            }
        }
        .onChange(of: hasHealthIssue) { wasIssue, isIssue in
            if isIssue {
                setHealthExpanded(true)
            } else if wasIssue && !isIssue {
                setHealthExpanded(false)
            }
        }
    }

    private func setHealthExpanded(_ expanded: Bool) {
        if reduceMotion {
            isHealthDetailsExpanded = expanded
        } else {
            withAnimation(QuickDesignTokens.Springs.gentle.animation) {
                isHealthDetailsExpanded = expanded
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("概览")
                    .font(QuickDesignTokens.Typography.pageTitleFont)
                    .foregroundStyle(tokens.text)
                Text("Finder 右键扩展状态与高频功能入口")
                    .font(QuickDesignTokens.Typography.bodyFont)
                    .foregroundStyle(tokens.secondaryText)
            }
            Spacer()
        }
    }

    private func sectionEyebrow(_ title: String) -> some View {
        Text(title)
            .font(QuickDesignTokens.Typography.captionFont)
            .foregroundStyle(tokens.tertiaryText)
            .padding(.leading, 2)
    }

    // MARK: - Compact Top Health Status Bar & Expandable Self-Check Panel

    private var compactHealthStatusBar: some View {
        let isCritical = healthReport.highestSeverity == .critical
        let issueToneColor: Color = isCritical ? tokens.statusDangerFg : tokens.statusWarningFg
        let barShape = RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Circle()
                    .fill(hasHealthIssue ? issueToneColor : tokens.statusSuccessFg)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)

                if hasHealthIssue {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(healthReport.summaryHeadline)
                            .font(.system(size: QuickDesignTokens.Typography.body, weight: .semibold))
                            .foregroundStyle(tokens.text)
                            .lineLimit(1)

                        Text(healthReport.summaryDetail)
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(2)
                    }
                } else {
                    Text(healthReport.summaryHeadline)
                        .font(.system(size: QuickDesignTokens.Typography.body, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(tokens.text)
                        .lineLimit(1)
                }

                Spacer(minLength: 10)

                if !hasHealthIssue {
                    HStack(spacing: 12) {
                        telemetryInline(
                            label: "扩展",
                            value: state.extensionMemoryFootprintMB.map { String(format: "%.1f MB", $0) } ?? "待机"
                        )
                        Rectangle()
                            .fill(tokens.divider)
                            .frame(width: 1, height: 14)
                        telemetryInline(
                            label: "宿主",
                            value: String(format: "%.1f MB", state.memoryFootprintMB)
                        )
                    }
                    .padding(.trailing, 4)

                    Button {
                        setHealthExpanded(!isHealthDetailsExpanded)
                    } label: {
                        HStack(spacing: 4) {
                            Text(isHealthDetailsExpanded ? "收起详情" : "查看详情")
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .rotationEffect(.degrees(isHealthDetailsExpanded ? 180 : 0))
                        }
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .accessibilityLabel(isHealthDetailsExpanded ? "收起健康自检详情" : "展开健康自检详情")

                    Button("重新检测") {
                        state.refreshIntegrationStatus(forceContainerProbe: true)
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                    .disabled(state.isRunningHealthRepair)
                } else {
                    HStack(spacing: 8) {
                        Button(state.isRunningHealthRepair ? "修复中…" : "一键修复全部") {
                            state.repairAllHealthIssues()
                        }
                        .buttonStyle(FrostPrimaryPillButtonStyle())
                        .disabled(state.isRunningHealthRepair)

                        Button {
                            setHealthExpanded(!isHealthDetailsExpanded)
                        } label: {
                            HStack(spacing: 4) {
                                Text(isHealthDetailsExpanded ? "收起诊断" : "展开诊断")
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .semibold))
                                    .rotationEffect(.degrees(isHealthDetailsExpanded ? 180 : 0))
                            }
                        }
                        .buttonStyle(FrostSecondaryPillButtonStyle())
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, hasHealthIssue ? 12 : 10)

            if isHealthDetailsExpanded {
                Rectangle()
                    .fill(hasHealthIssue ? issueToneColor.opacity(tokens.isDark ? 0.14 : 0.12) : tokens.divider)
                    .frame(height: 1)
                    .padding(.horizontal, 14)

                VStack(spacing: 0) {
                    ForEach(Array(healthReport.items.enumerated()), id: \.element.id) { index, item in
                        healthDiagnosticRow(item)
                        if index < healthReport.items.count - 1 {
                            Rectangle()
                                .fill(tokens.divider.opacity(0.75))
                                .frame(height: 1)
                                .padding(.leading, 32)
                                .padding(.trailing, 14)
                        }
                    }
                }
                .padding(.vertical, 6)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .opacity.combined(with: .move(edge: .top))
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if reduceTransparency {
                barShape
                    .fill(tokens.elevatedSurface)
                    .overlay(hasHealthIssue ? barShape.fill(issueToneColor.opacity(0.06)) : nil)
            } else if hasHealthIssue {
                barShape
                    .fill(tokens.elevatedSurface.opacity(tokens.isDark ? 0.76 : 0.86))
                    .overlay(barShape.fill(issueToneColor.opacity(0.06)))
            } else {
                barShape
                    .fill(.regularMaterial)
                    .overlay(barShape.fill(tokens.elevatedSurface.opacity(tokens.isDark ? 0.84 : 0.90)))
            }
        }
        .overlay(
            barShape.strokeBorder(
                hasHealthIssue ? issueToneColor.opacity(tokens.isDark ? 0.16 : 0.14) : tokens.borderHairline,
                lineWidth: 1
            )
        )
        .shadow(
            color: Color.black.opacity(hasHealthIssue ? 0 : (tokens.isDark ? 0.20 : 0.045)),
            radius: hasHealthIssue ? 0 : 7,
            x: 0,
            y: hasHealthIssue ? 0 : 2
        )
        .animation(QuickDesignTokens.Springs.gentle.animation(reduceMotion: reduceMotion), value: hasHealthIssue)
        .animation(QuickDesignTokens.Springs.gentle.animation(reduceMotion: reduceMotion), value: isHealthDetailsExpanded)
    }

    private func healthDiagnosticRow(_ item: HealthCheckItem) -> some View {
        let dotColor: Color = {
            switch item.severity {
            case .healthy: return tokens.statusSuccessFg
            case .warning: return tokens.statusWarningFg
            case .critical: return tokens.statusDangerFg
            }
        }()

        return HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)
                .padding(.top, 5)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(item.kind.title)
                        .font(.system(size: QuickDesignTokens.Typography.body, weight: .semibold))
                        .foregroundStyle(tokens.text)
                        .lineLimit(1)
                    Text(item.summary)
                        .font(QuickDesignTokens.Typography.captionFont)
                        .monospacedDigit()
                        .foregroundStyle(item.severity.isIssue ? dotColor : tokens.secondaryText)
                        .lineLimit(1)
                }

                Text(item.detail)
                    .font(QuickDesignTokens.Typography.captionFont)
                    .foregroundStyle(tokens.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                if let feedback = item.lastFeedback, !feedback.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: item.severity.isIssue ? "info.circle" : "checkmark.circle")
                            .font(.system(size: 10.5, weight: .medium))
                        Text(feedback)
                            .font(QuickDesignTokens.Typography.captionFont)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(item.severity.isIssue ? tokens.secondaryText : tokens.statusSuccessFg)
                    .padding(.top, 1)
                }
            }

            Spacer(minLength: 10)

            if !item.actions.isEmpty {
                HStack(spacing: 6) {
                    ForEach(item.actions) { action in
                        if action.isPrimary {
                            Button(action.title) {
                                state.performHealthRepairAction(action.kind)
                            }
                            .buttonStyle(FrostPrimaryPillButtonStyle())
                            .controlSize(.small)
                            .disabled(state.isRunningHealthRepair)
                        } else {
                            Button(action.title) {
                                state.performHealthRepairAction(action.kind)
                            }
                            .buttonStyle(FrostSecondaryPillButtonStyle())
                            .controlSize(.small)
                            .disabled(state.isRunningHealthRepair)
                        }
                    }
                }
                .padding(.top, 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    private func telemetryInline(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(tokens.tertiaryText)
            Text(value)
                .font(QuickDesignTokens.Typography.monoFont.weight(.medium))
                .monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())
                .foregroundStyle(tokens.secondaryText)
                .lineLimit(1)
        }
    }

    // MARK: - Tier 1: Primary High-Frequency Cards

    private var primaryActionsEntryCard: some View {
        let activeTools = state.settings.toolbox.items.filter(\.enabled)
        let activeApps = activeTools.filter { $0.kind == .openApp }.prefix(3).map(\.displayName)
        let quickNoteEnabled = activeTools.contains { $0.kind == .quickNoteEditor }
        let quickZipEnabled = activeTools.contains { $0.kind == .quickZipArchive }

        return Button {
            navigate(to: .actions)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                            .fill(tokens.selectionBg)
                            .frame(width: 34, height: 34)
                        Image(systemName: "cursorarrow.click.2")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(tokens.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("右键动作与 IDE")
                            .font(QuickDesignTokens.Typography.titleFont)
                            .foregroundStyle(tokens.text)
                            .lineLimit(1)
                        Text(state.settings.general.menuDisplayStyle.displayTitle)
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(activeTools.count)")
                            .font(.system(size: QuickDesignTokens.Typography.body, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .foregroundStyle(tokens.text)
                        Text("项启用")
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.tertiaryText)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(activeApps.isEmpty ? "终端直达、路径拷贝、剪切移动与图片格式转换" : activeApps.joined(separator: " · "))
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.text.opacity(0.90))
                        .lineLimit(1)

                    if quickNoteEnabled || quickZipEnabled {
                        HStack(spacing: 12) {
                            if quickNoteEnabled {
                                companionLinkageLine(name: "QuickNote", installed: state.quickNoteInstalled)
                            }
                            if quickZipEnabled {
                                companionLinkageLine(name: "QuickZip", installed: state.quickZipInstalled)
                            }
                        }
                    } else {
                        Text("支持自定义排序、拖入 .app 扩展终端与编辑器动作。")
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                HStack {
                    Text("管理动作与排序")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.accent)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tokens.tertiaryText)
                }
            }
            .padding(18)
            .frame(minHeight: 162, alignment: .topLeading)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
            .quickCardHoverLift(cornerRadius: QuickRadii.panel)
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func companionLinkageLine(name: String, installed: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(installed ? tokens.statusSuccessFg : tokens.statusWarningFg)
                .frame(width: 6, height: 6)
            Text(installed ? "已联动 \(name)" : "\(name) 未安装")
                .font(QuickDesignTokens.Typography.captionFont)
                .foregroundStyle(installed ? tokens.secondaryText : tokens.statusWarningFg)
                .lineLimit(1)
        }
    }

    private var primaryTemplatesEntryCard: some View {
        let enabledTemplates = state.settings.newFile.templates.filter(\.enabled)
        let previewNames = enabledTemplates.prefix(5).map(\.name).joined(separator: " · ")

        return Button {
            navigate(to: .templates)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                            .fill(tokens.selectionBg)
                            .frame(width: 34, height: 34)
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(tokens.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("新建文件模板")
                            .font(QuickDesignTokens.Typography.titleFont)
                            .foregroundStyle(tokens.text)
                            .lineLimit(1)
                        Text("Rust 独占安全创建 · 自动顺延防覆盖")
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(enabledTemplates.count)")
                            .font(.system(size: QuickDesignTokens.Typography.body, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .foregroundStyle(tokens.text)
                        Text("个模板")
                            .font(QuickDesignTokens.Typography.captionFont)
                            .foregroundStyle(tokens.tertiaryText)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(previewNames.isEmpty ? "暂未启用新建模板" : previewNames)
                        .font(QuickDesignTokens.Typography.bodyFont)
                        .foregroundStyle(tokens.text.opacity(0.90))
                        .lineLimit(2)

                    Text("覆盖 Markdown、Office、开发者预设与本地导入模板。")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                HStack {
                    Text("管理模板与正文")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.accent)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tokens.tertiaryText)
                }
            }
            .padding(18)
            .frame(minHeight: 162, alignment: .topLeading)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
            .quickCardHoverLift(cornerRadius: QuickRadii.panel)
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tier 2: Secondary Utility Entry Cards

    private var secondaryFoldersEntryCard: some View {
        let favCount = state.settings.favorites.items.count
        let sendCount = state.settings.sendTo.destinations.count

        return Button {
            navigate(to: .folders)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "folder")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(tokens.accent)
                        .frame(width: 24)
                    Text("目录直达与传输")
                        .font(QuickDesignTokens.Typography.titleFont)
                        .foregroundStyle(tokens.text)
                        .lineLimit(1)
                    Spacer()
                    Text(state.settings.favorites.enabled ? "\(favCount) 常用 · \(sendCount) 目标" : "常用目录已停用")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tokens.tertiaryText)
                }

                Text("在 Finder 右键快速直达常用目录，或一键移动 / 复制所选文件到目标位置。")
                    .font(QuickDesignTokens.Typography.captionFont)
                    .foregroundStyle(tokens.secondaryText)
                    .lineLimit(2)
            }
            .padding(16)
            .frame(minHeight: 96, alignment: .topLeading)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
            .quickCardHoverLift(cornerRadius: QuickRadii.panel)
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var secondaryIconsEntryCard: some View {
        let presets = Array(FolderIconPreset.builtInPresets.prefix(4))
        let customCount = state.settings.folderIcons.customIcons.count

        return Button {
            navigate(to: .icons)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles.rectangle.stack")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(tokens.accent)
                        .frame(width: 24)
                    Text("文件夹图标工坊")
                        .font(QuickDesignTokens.Typography.titleFont)
                        .foregroundStyle(tokens.text)
                        .lineLimit(1)
                    Spacer()
                    Text("\(FolderIconPreset.builtInPresets.count) 内置 · \(customCount) 自定义")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tokens.tertiaryText)
                }

                HStack(spacing: 10) {
                    ForEach(presets) { preset in
                        Image(nsImage: FolderIconRenderer.renderFolderPresetIcon(preset, size: 40))
                            .resizable()
                            .frame(width: 28, height: 28)
                    }
                    Spacer()
                    Text(state.settings.folderIcons.enabledInContextMenu ? "右键菜单已开启" : "右键菜单已隐藏")
                        .font(QuickDesignTokens.Typography.captionFont)
                        .foregroundStyle(tokens.tertiaryText)
                }
            }
            .padding(16)
            .frame(minHeight: 96, alignment: .topLeading)
            .frostGlassCard(cornerRadius: QuickRadii.panel)
            .quickCardHoverLift(cornerRadius: QuickRadii.panel)
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.panel, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tier 3: Runtime & Update Strip

    private var runtimeFooterStrip: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("v\(updateManager.currentVersion)")
                        .font(QuickDesignTokens.Typography.monoFont.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(tokens.text)
                    Text("·")
                        .foregroundStyle(tokens.tertiaryText)
                    Text(state.rustVersionText)
                        .font(QuickDesignTokens.Typography.monoFont)
                        .monospacedDigit()
                        .foregroundStyle(tokens.secondaryText)
                        .lineLimit(1)
                    if isUpdateFailed {
                        StatusPill(text: "更新异常", tone: .red)
                    }
                }
                Text(updateStatusLine)
                    .font(QuickDesignTokens.Typography.captionFont)
                    .monospacedDigit()
                    .foregroundStyle(tokens.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            if case .available = updateManager.phase {
                Button("立即更新并重启") {
                    Task { await updateManager.downloadAndInstallUpdate() }
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
            } else {
                Button(updateManager.phase.isBusy ? "检查中…" : "检查更新") {
                    Task { await updateManager.checkForUpdates(silent: false) }
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                .disabled(updateManager.phase.isBusy)
            }

            Button("偏好设置") {
                navigate(to: .settings)
            }
            .buttonStyle(FrostSecondaryPillButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var updateStatusLine: String {
        switch updateManager.phase {
        case .idle:
            return "无轮询定时器 · 空闲 0% CPU · 外观与入口开关均可在「设置」中调整"
        case .checking:
            return "正在检查 GitHub Releases 最新版本…"
        case let .upToDate(ver):
            return "当前已是最新版本（v\(ver)）。"
        case let .available(manifest, _):
            return "发现新版本 v\(manifest.version)（Build \(manifest.build)），支持应用内一键替换重启。"
        case let .downloading(p):
            return "正在下载更新包：\(Int(p * 100))%"
        case .verifying:
            return "正在校验 SHA-256 与代码签名…"
        case .installing:
            return "正在原子替换应用并重启…"
        case let .failed(msg):
            return msg
        }
    }

    private func navigate(to section: SettingsSection) {
        if reduceMotion {
            state.selectedSection = section
        } else {
            withAnimation(QuickDesignTokens.Springs.gentle.animation) {
                state.selectedSection = section
            }
        }
    }
}

private struct StaggerRevealModifier: ViewModifier {
    let index: Int
    let appeared: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let clampedDelay = Double(min(index, 7)) * 0.045
        content
            .opacity(reduceMotion || appeared ? 1 : 0)
            .offset(y: reduceMotion || appeared ? 0 : 8)
            .animation(
                reduceMotion ? nil : QuickDesignTokens.Springs.gentle.animation.delay(clampedDelay),
                value: appeared
            )
    }
}
