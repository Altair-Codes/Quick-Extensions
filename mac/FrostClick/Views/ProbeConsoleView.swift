import SwiftUI

struct ProbeConsoleView: View {
    @Bindable var state: ProbeAppState
    @Bindable var updateManager: AppUpdateManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                updateCard
                integrationCard
                scopeAndAppCard
                telemetryCard
            }
            .padding(20)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var headerCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "cursorarrow.click.2")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(red: 0.61, green: 0.90, blue: 1.00), Color(red: 0.01, green: 0.52, blue: 0.78)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 52, height: 52)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("霜键 · FrostClick")
                    .font(.title2.weight(.semibold))
                Text("一键触达，无限可能。 · T00/T01 真机探针控制台")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(state.rustVersionText)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("刷新状态") {
                state.refreshIntegrationStatus()
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .frostGlassCard()
    }

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("应用内更新（GitHub Releases 自更新）")
                        .font(.headline)
                    Text("当前版本：v\(updateManager.currentVersion) (Build \(updateManager.currentBuild) · \(updateManager.currentArch)) · 源：Altair-Codes/frost-click")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("启动时自动检查", isOn: $updateManager.autoCheckOnLaunch)
                    .toggleStyle(.switch)
                    .controlSize(.small)

                Button("检查更新") {
                    Task {
                        await updateManager.checkForUpdates(silent: false)
                    }
                }
                .buttonStyle(.bordered)
                .disabled(updateManager.phase.isBusy)
            }

            switch updateManager.phase {
            case .idle:
                if let checked = updateManager.lastCheckedAt {
                    Text("上次检查：\(checked.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .checking:
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在检查 GitHub Releases 最新版本…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            case let .upToDate(ver):
                Label("当前已是最新版本（v\(ver)）。", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
            case let .available(manifest, asset):
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("发现新版本 v\(manifest.version) (Build \(manifest.build))", systemImage: "sparkles")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.cyan)
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: Int64(asset.sizeBytes), countStyle: .file))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if !manifest.releaseNotes.isEmpty {
                        Text(manifest.releaseNotes)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        Button("立即更新并重启") {
                            Task {
                                await updateManager.downloadAndInstallUpdate()
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        Button("前往 Releases 页面") {
                            updateManager.openReleasesPage()
                        }
                        .buttonStyle(.link)
                    }
                }
                .padding(10)
                .background(Color.cyan.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            case let .downloading(progress):
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: progress) {
                        Text("正在下载更新包：\(Int(progress * 100))%")
                            .font(.callout)
                    }
                }
            case .verifying:
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在校验 SHA-256 摘要与代码签名…")
                        .font(.callout)
                }
            case .installing:
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在原子替换应用并重启…")
                        .font(.callout)
                }
            case let .failed(message):
                HStack(alignment: .top, spacing: 8) {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.red)
                    Spacer()
                    Button("打开 Releases") {
                        updateManager.openReleasesPage()
                    }
                    .buttonStyle(.link)
                }
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var integrationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("1. 系统集成与容器状态")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                GridRow {
                    Text("Finder Sync 扩展")
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        statusBadge(
                            title: extensionLabel,
                            ok: state.extensionEnabled == true
                        )
                        Button("打开扩展设置…") {
                            state.openExtensionSettings()
                        }
                        .buttonStyle(.link)
                    }
                }
                GridRow {
                    Text("App Group 容器")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        switch state.containerResolution {
                        case .appGroup:
                            statusBadge(title: "可用（\(FrostClickConstants.resolvedAppGroupIdentifier())）", ok: true)
                        case let .unavailable(reason):
                            statusBadge(title: "不可用（待配置签名或 Team）", ok: false)
                            Text(reason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                }
                GridRow {
                    Text("配置快照版本")
                        .foregroundStyle(.secondary)
                    Toggle("在菜单中启用「新建 Markdown」", isOn: Binding(
                        get: { state.isMarkdownEnabled },
                        set: { state.toggleMarkdownAction($0) }
                    ))
                }
            }

            if let errorMsg = state.lastErrorMessage {
                Label(errorMsg, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.14), value: errorMsg)
            } else {
                Label(state.lastStatusMessage, systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var scopeAndAppCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("2. 测试目录与常用编辑器")
                    .font(.headline)
                Spacer()
                Button("授权测试根目录…") {
                    state.authorizeTestFolder()
                }
                .buttonStyle(.borderedProminent)

                Button(state.primaryApp == nil ? "选择编辑器 .app…" : "更换编辑器（\(state.primaryApp?.displayName ?? "")）") {
                    state.choosePrimaryEditor()
                }
                .buttonStyle(.bordered)
            }

            if state.authorizedScopes.isEmpty {
                Text("尚未授权测试目录。点击「授权测试根目录…」，然后生成 demo / demo/src / readme.txt，并在 Finder 中右键实测。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(state.authorizedScopes) { scope in
                    HStack(spacing: 12) {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(.cyan)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(scope.displayName)
                                .font(.body.weight(.medium))
                            Text(scope.cachedPath)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button("生成 demo 夹具") {
                            state.createProbeFixtureTree(scopeId: scope.id)
                        }
                        .buttonStyle(.bordered)

                        Button("移除", role: .destructive) {
                            state.removeScope(id: scope.id)
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 4)
                }
            }

            if !state.serviceSelectedURLs.isEmpty {
                Divider()
                Text("最近从系统服务（NSServices）收到的目标：\(state.serviceSelectedURLs.count) 项")
                    .font(.callout.weight(.medium))
                HStack(spacing: 8) {
                    Button("用编辑器打开") {
                        state.manualRunAction(actionId: "open.primaryApp", on: state.serviceSelectedURLs)
                    }
                    Button("在终端打开") {
                        state.manualRunAction(actionId: "open.terminal", on: state.serviceSelectedURLs)
                    }
                    Button("新建 Markdown") {
                        state.manualRunAction(actionId: "new.md", on: state.serviceSelectedURLs)
                    }
                    Button("复制路径") {
                        state.manualRunAction(actionId: "copy.path", on: state.serviceSelectedURLs)
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var telemetryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("3. 脱敏探针遥测事件（不记录真实路径）")
                    .font(.headline)
                Spacer()
                Button("清空") {
                    state.clearTelemetry()
                }
                .buttonStyle(.borderless)
                .disabled(state.telemetryEvents.isEmpty)
            }

            if state.telemetryEvents.isEmpty {
                Text("暂无 Finder Sync / NSServices 事件。请在 Finder 已授权目录内右键空白处、单文件、单目录或多选后点击刷新。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(state.telemetryEvents.prefix(20)) { evt in
                    HStack(spacing: 10) {
                        Text(evt.source)
                            .font(.caption.monospaced())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.cyan.opacity(0.15), in: Capsule())
                        Text("\(evt.menuKind) · \(evt.targetKind) (count=\(evt.selectionCount), empty=\(evt.targetEmpty ? "true" : "false"))")
                            .font(.caption)
                        Spacer()
                        Text(evt.outcome)
                            .font(.caption.monospaced())
                            .foregroundStyle(evt.outcome.contains("Failed") || evt.outcome.contains("failed") ? .red : .secondary)
                    }
                }
            }
        }
        .padding(16)
        .frostGlassCard()
    }

    private var extensionLabel: String {
        switch state.extensionEnabled {
        case .some(true): return "已启用"
        case .some(false): return "未启用（请在系统设置中勾选霜键）"
        case .none: return "待验证"
        }
    }

    private func statusBadge(title: String, ok: Bool) -> some View {
        Label(title, systemImage: ok ? "checkmark.seal.fill" : "clock.badge.questionmark")
            .font(.callout)
            .foregroundStyle(ok ? Color.green : Color.orange)
    }
}
