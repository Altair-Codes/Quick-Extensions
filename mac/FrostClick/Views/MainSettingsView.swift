import SwiftUI

struct MainSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    @Environment(QuickSuiteThemeStore.self) private var themeStore
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var sidebarNavNS
    @State private var showingTopBarPreview = false
    @State private var isGearHovered = false
    @State private var localToastText: String?
    @State private var localToastTask: Task<Void, Never>?

    private var primaryNavSections: [SettingsSection] {
        SettingsSection.allCases.filter { $0 != .settings }
    }

    private var activeToast: (id: String, text: String, isError: Bool, isEphemeral: Bool)? {
        if let err = state.lastErrorMessage {
            return ("err:\(err)", err, true, false)
        }
        if let local = localToastText {
            return ("local:\(local)", local, false, true)
        }
        if state.lastStatusMessage != "已就绪" {
            return ("status:\(state.lastStatusMessage)", state.lastStatusMessage, false, false)
        }
        return nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topBar

                HStack(spacing: 0) {
                    floatingSidebar

                    detailView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .hideMacOSScrollBars(trigger: state.selectedSection)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if let toast = activeToast {
                dynamicIslandToast(text: toast.text, isError: toast.isError, isEphemeral: toast.isEphemeral)
                    .id(toast.id)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .scale(scale: 0.92, anchor: .bottom).combined(with: .opacity)
                    )
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .animation(
            reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.22),
            value: activeToast?.id
        )
        .background(windowCanvasBackground)
        .sheet(isPresented: $showingTopBarPreview) {
            QuickSuiteThemedRoot(themeStore: themeStore) {
                MenuPreviewSheetView(state: state)
                    .background(WindowAppearanceSync(appearance: themeStore.nsAppearance))
            }
        }
    }

    private var windowCanvasBackground: some View {
        ZStack {
            tokens.canvas
            if !reduceTransparency {
                RadialGradient(
                    colors: [
                        tokens.accent.opacity(tokens.isDark ? 0.11 : 0.065),
                        .clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 560
                )
                LinearGradient(
                    colors: [
                        tokens.surface.opacity(tokens.isDark ? 0.36 : 0.42),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: UnitPoint(x: 0.5, y: 0.34)
                )
            }
        }
        .ignoresSafeArea()
    }

    /// 48pt full-height transparent titlebar coaxial with macOS traffic lights (centerY = 24pt).
    private var topBar: some View {
        ZStack {
            WindowDragHandle()

            // Centered current section capsule
            HStack(spacing: 6) {
                Image(systemName: state.selectedSection.systemImage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tokens.accent)
                Text(state.selectedSection.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(tokens.text)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
            .quickGlassCapsule()
            .allowsHitTesting(false)

            HStack(spacing: 12) {
                // Left safe margin for macOS traffic lights (x = 16..76) coaxial at centerY = 24pt
                HStack(spacing: 6) {
                    Image(systemName: "cursorarrow.click.2")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(tokens.accent)
                    Text("快捷扩展")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.text.opacity(0.90))
                        .lineLimit(1)
                }
                .padding(.leading, 88)
                .allowsHitTesting(false)

                Spacer(minLength: 16)

                topBarRightCapsule
                    .padding(.trailing, 14)
            }
        }
        .frame(height: 48)
        .frame(maxWidth: .infinity)
    }

    private var topBarRightCapsule: some View {
        let isCurrentlyDark = themeStore.resolvedColorScheme(systemColorScheme: colorScheme) == .dark
        let modeBadge = themeStore.mode == .system ? "（跟随系统）" : (themeStore.mode == .dark ? "（夜晚）" : "（白日）")

        return HStack(spacing: 2) {
            Button {
                let next = themeStore.toggleDayNight(systemColorScheme: colorScheme)
                showLocalToast(next == .dark ? "已切换至夜晚模式" : "已切换至白日模式")
            } label: {
                Image(systemName: isCurrentlyDark ? "moon.fill" : "sun.max.fill")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(
                        themeStore.mode == .system
                            ? tokens.text.opacity(0.84)
                            : tokens.accent
                    )
                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            }
            .buttonStyle(QuickTopBarIconButtonStyle(size: 28))
            .overlay {
                RightClickActionOverlay {
                    themeStore.resetToSystem()
                    showLocalToast("已恢复跟随系统外观")
                }
            }
            .help("单击切换白日/夜晚 · 右键恢复跟随系统 \(modeBadge)")
            .accessibilityLabel("切换白日或夜晚模式，当前\(themeStore.mode.title)")
            .accessibilityAction(named: "恢复跟随系统") {
                themeStore.resetToSystem()
                showLocalToast("已恢复跟随系统外观")
            }

            Button {
                showingTopBarPreview = true
            } label: {
                Image(systemName: "eye")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .buttonStyle(QuickTopBarIconButtonStyle(size: 28))
            .help("实时预览 Finder 右键菜单")
            .accessibilityLabel("预览右键菜单")
        }
        .padding(2)
        .frame(height: 32)
        .quickGlassCapsule()
    }

    private var floatingSidebar: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(primaryNavSections) { section in
                    sidebarRow(section)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 10)

            Spacer(minLength: 0)

            sidebarFooter
        }
        .frame(width: 184)
        .frame(maxHeight: .infinity)
        .quickGlassCard(tier: .shell, cornerRadius: QuickRadii.shell, expandsWidth: false)
        .padding(.leading, 8)
        .padding(.bottom, 8)
        .padding(.top, 2)
    }

    private func sidebarRow(_ section: SettingsSection) -> some View {
        let isSelected = state.selectedSection == section
        return Button {
            selectSection(section)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13.5, weight: .medium))
                    .frame(width: 18, alignment: .center)
                    .foregroundStyle(isSelected ? tokens.onAccent : tokens.secondaryText)
                Text(section.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(isSelected ? tokens.onAccent : tokens.text.opacity(0.90))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .fill(tokens.accent)
                        .overlay(
                            RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(tokens.isDark ? 0.24 : 0.34), .clear],
                                        startPoint: .top,
                                        endPoint: .center
                                    ),
                                    lineWidth: 1
                                )
                        )
                        .shadow(color: tokens.accent.opacity(tokens.isDark ? 0.30 : 0.22), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "sidebar-active-pill", in: sidebarNavNS)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var sidebarFooter: some View {
        let isSettingsActive = state.selectedSection == .settings
        let hasUpdate: Bool = {
            if case .available = updateManager.phase { return true }
            return false
        }()

        return VStack(spacing: 0) {
            Rectangle()
                .fill(tokens.divider)
                .frame(height: 1)
                .padding(.horizontal, 10)

            HStack(spacing: 6) {
                Button {
                    selectSection(.settings)
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: isSettingsActive ? "gearshape.fill" : "gearshape")
                            .font(.system(size: 15.5, weight: .medium))
                            .foregroundStyle(isSettingsActive ? tokens.accent : tokens.text)
                            .opacity(isSettingsActive || isGearHovered ? 1.0 : 0.78)
                            .rotationEffect(.degrees(isGearHovered && !reduceMotion ? 35 : 0))
                            .animation(
                                reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.14),
                                value: isGearHovered
                            )
                            .frame(width: 28, height: 28)

                        if hasUpdate {
                            Circle()
                                .fill(tokens.accent)
                                .frame(width: 6.5, height: 6.5)
                                .overlay(
                                    Circle().strokeBorder(tokens.elevatedSurface, lineWidth: 1.2)
                                )
                                .offset(x: -2, y: 2)
                        }
                    }
                    .background(
                        Circle().fill(
                            isSettingsActive
                                ? tokens.accentSoftBg
                                : (isGearHovered ? tokens.subtleControlBg : Color.clear)
                        )
                    )
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .onHover { isGearHovered = $0 }
                .help("打开设置与主题外观 (⌘,)")
                .accessibilityLabel(hasUpdate ? "设置，检测到新版本更新" : "设置")
                .accessibilityAddTraits(isSettingsActive ? .isSelected : [])

                Circle()
                    .fill(state.extensionEnabled == true ? tokens.statusSuccessFg : tokens.statusWarningFg)
                    .frame(width: 6.5, height: 6.5)

                Text(state.extensionEnabled == true ? "已启用" : "未启用")
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(tokens.secondaryText)

                Spacer(minLength: 2)

                Text("v\(updateManager.currentVersion)")
                    .font(.caption.monospaced().monospacedDigit())
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(tokens.tertiaryText)
            }
            .padding(.horizontal, 10)
            .frame(height: 38)
        }
    }

    private func selectSection(_ section: SettingsSection) {
        if reduceMotion {
            state.selectedSection = section
        } else {
            withAnimation(.spring(duration: 0.35, bounce: 0.14)) {
                state.selectedSection = section
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch state.selectedSection {
        case .overview:
            OverviewDashboardView(state: state, updateManager: updateManager)
        case .actions:
            ToolboxSettingsView(state: state)
        case .templates:
            NewFileSettingsView(state: state)
        case .folders:
            FoldersHubView(state: state)
        case .icons:
            FolderIconSettingsView(state: state)
        case .settings:
            GeneralSettingsView(state: state, updateManager: updateManager)
        }
    }

    private func showLocalToast(_ message: String) {
        localToastTask?.cancel()
        localToastText = message
        localToastTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1800))
            if !Task.isCancelled && localToastText == message {
                localToastText = nil
            }
        }
    }

    private func dynamicIslandToast(text: String, isError: Bool, isEphemeral: Bool) -> some View {
        let shape = Capsule()
        return HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isError ? tokens.statusDangerFg : tokens.statusSuccessFg)

            Text(text)
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(tokens.toastText)
                .lineLimit(1)

            Button {
                if isEphemeral {
                    localToastTask?.cancel()
                    localToastText = nil
                } else {
                    state.lastErrorMessage = nil
                    state.lastStatusMessage = "已就绪"
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tokens.toastText.opacity(0.68))
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭提示")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            if reduceTransparency {
                shape.fill(tokens.toastBg.opacity(1.0))
            } else {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(tokens.toastBg))
            }
        }
        .overlay(shape.strokeBorder(tokens.toastBorder, lineWidth: 1))
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [tokens.toastHighlight, .clear],
                    startPoint: .top,
                    endPoint: .center
                ),
                lineWidth: 1
            )
        )
        .shadow(color: Color.black.opacity(tokens.isDark ? 0.45 : 0.22), radius: 14, x: 0, y: 6)
        .padding(.bottom, 14)
    }
}
