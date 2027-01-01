import SwiftUI

struct OverviewDashboardView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager
    @AppStorage("frostclick.onboardingDismissed") private var onboardingDismissed: Bool = false

    @Environment(\.quickSuiteTokens) private var tokens

    private let columns = [
        GridItem(.flexible(minimum: 340), spacing: 14, alignment: .top),
        GridItem(.flexible(minimum: 340), spacing: 14, alignment: .top),
    ]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    Text("概览")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(tokens.text)
                    Spacer()
                    visibilityQuickCapsule
                    StatusPill(
                        text: osPlatformBadgeText,
                        tone: .ice,
                        useLiquidGlass: true
                    )
                }

                if !onboardingDismissed || state.extensionEnabled != true {
                    onboardingBanner
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    finderExtensionCard
                    templatesSummaryCard
                    foldersSummaryCard
                    toolboxSummaryCard
                    iconWorkshopCard
                    runtimeAndUpdateCard
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 22)
        }
        .scrollIndicators(.hidden)
    }

    private var visibilityQuickCapsule: some View {
        HStack(spacing: 12) {
            Toggle("Dock 栏", isOn: Binding(
                get: { state.showInDock },
                set: { state.setShowInDock($0) }
            ))
            Toggle("顶部栏", isOn: Binding(
                get: { state.showMenuBarIcon },
                set: { state.setShowMenuBarIcon($0) }
            ))
        }
        .font(.caption.weight(.medium))
        .toggleStyle(.switch)
        .controlSize(.mini)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .quickGlassCapsule()
    }

    private var osPlatformBadgeText: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        if #available(macOS 26.0, *) {
            return "macOS \(v.majorVersion).\(v.minorVersion) · 液态玻璃"
        }
        return "macOS \(v.majorVersion).\(v.minorVersion) · 原生材质"
    }

    private var finderExtensionCard: some View {
        let enabled = state.extensionEnabled == true
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Finder 右键扩展", systemImage: "cursorarrow.click.2")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(
                    text: enabled ? "已启用" : "未启用",
                    tone: enabled ? .green : .red
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("作用范围：\(state.settings.general.scopeMode.displayTitle)")
                    .font(.subheadline.weight(.medium))
                Text(containerSummaryText)
                    .font(.caption)
                    .foregroundStyle(tokens.secondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                if !enabled {
                    Button("打开扩展设置") {
                        state.openExtensionSettings()
                    }
                    .buttonStyle(FrostPrimaryPillButtonStyle())
                } else {
                    Button("打开扩展设置") {
                        state.openExtensionSettings()
                    }
                    .buttonStyle(FrostSecondaryPillButtonStyle())
                }

                Button("刷新状态") {
                    state.refreshIntegrationStatus(forceContainerProbe: true)
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                Spacer()
            }
        }
        .padding(16)
        .frame(minHeight: 156)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var templatesSummaryCard: some View {
        let enabledTemplates = state.settings.newFile.templates.filter(\.enabled)
        let previewNames = enabledTemplates.prefix(5).map(\.name).joined(separator: "、")
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("新建文件模板", systemImage: "doc.badge.plus")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(text: "已启用 \(enabledTemplates.count) 项", tone: .ice)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(previewNames.isEmpty ? "暂未启用模板" : previewNames)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(2)
                Text("Rust 独占防覆盖创建 · 自动顺延命名（未命名.md → 未命名 2.md）")
                    .font(.caption)
                    .foregroundStyle(tokens.secondaryText)
            }

            Spacer(minLength: 0)

            HStack {
                Toggle("提示音", isOn: Binding(
                    get: { state.settings.newFile.playSound },
                    set: { state.settings.newFile.playSound = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Spacer()

                Button("管理模板") {
                    state.selectedSection = .templates
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
        .padding(16)
        .frame(minHeight: 156)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var foldersSummaryCard: some View {
        let favCount = state.settings.favorites.items.count
        let sendCount = state.settings.sendTo.destinations.count
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("目录直达与传输", systemImage: "folder")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(
                    text: state.settings.favorites.enabled ? "运行中" : "已停用",
                    tone: state.settings.favorites.enabled ? .green : .neutral
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("常用目录 \(favCount) 个 · 发送目标 \(sendCount) 个")
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                Text("支持在 Finder 右键直达目录，或一键移动 / 复制文件到指定文件夹。")
                    .font(.caption)
                    .foregroundStyle(tokens.secondaryText)
            }

            Spacer(minLength: 0)

            HStack {
                Toggle("启用常用目录", isOn: Binding(
                    get: { state.settings.favorites.enabled },
                    set: { state.settings.favorites.enabled = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Spacer()

                Button("进入目录直达") {
                    state.selectedSection = .folders
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
        .padding(16)
        .frame(minHeight: 156)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var toolboxSummaryCard: some View {
        let activeTools = state.settings.toolbox.items.filter(\.enabled)
        let activeApps = activeTools.filter { $0.kind == .openApp }.prefix(3).map(\.displayName)
        let quickZipEnabled = activeTools.contains { $0.kind == .quickZipArchive }
        let quickNoteEnabled = activeTools.contains { $0.kind == .quickNoteEditor }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("右键动作与 IDE", systemImage: "wrench.and.screwdriver")
                    .font(.headline)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 4)
                StatusPill(text: "已启用 \(activeTools.count) 项", tone: .ice)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(activeApps.isEmpty ? "已配置终端与文件工具箱" : activeApps.joined(separator: " · "))
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                if quickNoteEnabled || quickZipEnabled {
                    HStack(spacing: 6) {
                        if quickNoteEnabled {
                            StatusPill(
                                text: state.quickNoteInstalled ? "已联动 QuickNote" : "QuickNote 未安装",
                                tone: state.quickNoteInstalled ? .green : .orange
                            )
                        }
                        if quickZipEnabled {
                            StatusPill(
                                text: state.quickZipInstalled ? "已联动 QuickZip" : "QuickZip 未安装",
                                tone: state.quickZipInstalled ? .green : .orange
                            )
                        }
                    }
                } else {
                    Text("含拷贝路径、文件信息、剪切移动、解散文件夹、图片转换等动作。")
                        .font(.caption)
                        .foregroundStyle(tokens.secondaryText)
                }
            }

            Spacer(minLength: 0)

            HStack {
                Toggle("收纳进「快捷扩展」", isOn: Binding(
                    get: { state.settings.general.compactAllIntoSubmenu },
                    set: { state.settings.general.compactAllIntoSubmenu = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .help("开启后 Finder 右键仅显示「快捷扩展 ›」，悬停按分类展开多级子菜单；关闭则直接展开在右键菜单中")

                Spacer()

                Button("配置右键动作") {
                    state.selectedSection = .actions
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
        .padding(16)
        .frame(minHeight: 156)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var iconWorkshopCard: some View {
        let presets = Array(FolderIconPreset.builtInPresets.prefix(4))
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("文件夹图标工坊", systemImage: "sparkles.rectangle.stack")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(
                    text: "\(FolderIconPreset.builtInPresets.count) 款内置 + \(state.settings.folderIcons.customIcons.count) 自定义",
                    tone: .neutral
                )
            }

            HStack(spacing: 12) {
                ForEach(presets) { preset in
                    Image(nsImage: FolderIconRenderer.renderFolderPresetIcon(preset, size: 44))
                        .resizable()
                        .frame(width: 34, height: 34)
                }
                Spacer()
            }

            Spacer(minLength: 0)

            HStack {
                Toggle("右键菜单显示", isOn: Binding(
                    get: { state.settings.folderIcons.enabledInContextMenu },
                    set: { state.settings.folderIcons.enabledInContextMenu = $0; state.persistSettings() }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)

                Spacer()

                Button("进入图标工坊") {
                    state.selectedSection = .icons
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
            }
        }
        .padding(16)
        .frame(minHeight: 156)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var runtimeAndUpdateCard: some View {
        let hostMemText = String(format: "宿主 %.1f MB", state.memoryFootprintMB)
        let extTuple: (text: String, tone: FrostPillTone) = {
            if let extMB = state.extensionMemoryFootprintMB {
                return (
                    String(format: "扩展 %.1f MB · < 20 MB", extMB),
                    extMB < 20.0 ? .green : .red
                )
            }
            return ("扩展待机", .neutral)
        }()

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label("低占用事件驱动", systemImage: "bolt.shield")
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                StatusPill(text: extTuple.text, tone: extTuple.tone)
                StatusPill(text: hostMemText, tone: state.memoryFootprintMB > 120 ? .red : .ice)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("无轮询定时器 · 空闲 0% CPU · 当前版本 v\(updateManager.currentVersion)")
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                Text(updateStatusLine)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(tokens.secondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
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

                Button("重新检测") {
                    state.refreshIntegrationStatus(forceContainerProbe: true)
                }
                .buttonStyle(FrostSecondaryPillButtonStyle())
                Spacer()
            }
        }
        .padding(16)
        .frame(minHeight: 156)
        .frostGlassCard(cornerRadius: QuickRadii.panel)
    }

    private var containerSummaryText: String {
        switch state.containerResolution {
        case .appGroup:
            return "共享容器：App Group 已就绪，配置实时同步至扩展。"
        case let .applicationSupport(url):
            return "共享存储：\(url.path)（配置实时同步至扩展）"
        case let .unavailable(reason):
            return "共享存储异常：\(reason)"
        }
    }

    private var updateStatusLine: String {
        switch updateManager.phase {
        case .idle:
            return "Rust 核心：\(state.rustVersionText)"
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

    private var onboardingBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.title2)
                .foregroundStyle(tokens.accent)
            VStack(alignment: .leading, spacing: 3) {
                Text("快速上手 3 步")
                    .font(.subheadline.weight(.semibold))
                Text("1. 打开系统扩展并勾选「快捷扩展」  ·  2. 在「右键动作 / 新建模板」按需启用工具  ·  3. 前往 Finder 任意目录或文件右键体验。")
                    .font(.caption)
                    .foregroundStyle(tokens.secondaryText)
            }
            Spacer()
            if state.extensionEnabled != true {
                Button("开启扩展") {
                    state.openExtensionSettings()
                }
                .buttonStyle(FrostPrimaryPillButtonStyle())
            }
            Button("跳过") {
                onboardingDismissed = true
            }
            .buttonStyle(FrostSecondaryPillButtonStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frostGlassCard(cornerRadius: QuickRadii.shell)
    }
}
