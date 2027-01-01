import SwiftUI

private struct DynamicIslandToastItem: Equatable, Identifiable {
    let id = UUID()
    let key: String
    let text: String
    let isError: Bool
    var count: Int = 1
}

struct MainSettingsView: View {
    @Bindable var state: FrostClickAppState
    @Bindable var updateManager: AppUpdateManager

    @Environment(QuickSuiteThemeStore.self) private var themeStore
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var sidebarNavNS
    @Namespace private var glassNS

    @State private var showingTopBarPreview = false
    @State private var isGearHovered = false
    @State private var hoveredSection: SettingsSection?

    // Dynamic Island toast queue & shake state
    @State private var currentToast: DynamicIslandToastItem?
    @State private var pendingToasts: [DynamicIslandToastItem] = []
    @State private var toastDismissTask: Task<Void, Never>?
    @State private var errorShakeCount: CGFloat = 0

    private var primaryNavSections: [SettingsSection] {
        SettingsSection.allCases.filter { $0 != .settings }
    }

    var body: some View {
        ZStack(alignment: .top) {
            windowCanvasBackground

            HStack(spacing: 0) {
                QuickGlassEffectContainer(spacing: 10) {
                    floatingSidebar
                }

                detailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            overlayTopBar
        }
        .overlay(alignment: .bottom) {
            QuickGlassEffectContainer(spacing: 8) {
                if let toast = currentToast {
                    dynamicIslandToast(toast: toast, queuedCount: pendingToasts.count)
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .scale(scale: 0.90, anchor: .bottom).combined(with: .opacity)
                        )
                }
            }
            .animation(QuickDesignTokens.Springs.bouncy.animation(reduceMotion: reduceMotion), value: currentToast?.id)
            .animation(QuickDesignTokens.Springs.bouncy.animation(reduceMotion: reduceMotion), value: currentToast?.count)
            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: pendingToasts.count)
        }
        .ignoresSafeArea(.container, edges: .top)
        .onChange(of: state.lastErrorMessage) { _, newValue in
            if let err = newValue, !err.isEmpty {
                enqueueToast(text: err, isError: true)
            }
        }
        .onChange(of: state.lastStatusMessage) { _, newValue in
            if !newValue.isEmpty && newValue != "已就绪" {
                enqueueToast(text: newValue, isError: false)
            }
        }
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
                        tokens.ambientPrimary.opacity(tokens.ambientOpacityPrimary),
                        .clear
                    ],
                    center: .topLeading,
                    startRadius: 24,
                    endRadius: 620
                )
                RadialGradient(
                    colors: [
                        tokens.ambientSecondary.opacity(tokens.ambientOpacitySecondary),
                        .clear
                    ],
                    center: .bottomTrailing,
                    startRadius: 30,
                    endRadius: 560
                )
                RadialGradient(
                    colors: [
                        tokens.ambientSecondary.opacity(tokens.ambientOpacitySecondary * 0.72),
                        .clear
                    ],
                    center: .topTrailing,
                    startRadius: 12,
                    endRadius: 340
                )
            }
        }
        .ignoresSafeArea()
    }

    /// 48pt overlay titlebar coaxial with macOS traffic lights (`centerY = 24pt`).
    /// Content scrolls smoothly underneath this translucent overlay so liquid glass refracts live content.
    private var overlayTopBar: some View {
        ZStack {
            if !reduceTransparency {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        LinearGradient(
                            colors: [
                                tokens.titlebarSurface.opacity(tokens.isDark ? 0.56 : 0.62),
                                tokens.titlebarSurface.opacity(0.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0.0),
                                .init(color: .black.opacity(0.86), location: 0.68),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 54)
                    .allowsHitTesting(false)
            }

            WindowDragHandle()
                .frame(height: QuickDesignTokens.Geometry.titlebarHeight)

            HStack(spacing: 12) {
                // Brand identity cleanly after traffic light safe margin (x = 16..74, centerY = 24pt).
                // Intentionally omits the active section title so there is no duplicate header above page content.
                HStack(spacing: 6) {
                    Image(systemName: "cursorarrow.click.2")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(tokens.accent)
                    Text("快捷扩展")
                        .font(.system(size: QuickDesignTokens.Typography.body, weight: .semibold))
                        .foregroundStyle(tokens.text.opacity(0.88))
                        .lineLimit(1)
                }
                .padding(.leading, QuickDesignTokens.Geometry.trafficLightSafeLeading + 10)
                .allowsHitTesting(false)

                Spacer(minLength: 16)

                QuickGlassEffectContainer(spacing: 8) {
                    topBarRightCapsule
                }
                .padding(.trailing, 14)
            }
            .frame(height: QuickDesignTokens.Geometry.titlebarHeight)
        }
        .frame(height: QuickDesignTokens.Geometry.titlebarHeight, alignment: .top)
        .frame(maxWidth: .infinity)
    }

    private var topBarRightCapsule: some View {
        let isCurrentlyDark = themeStore.resolvedColorScheme(systemColorScheme: colorScheme) == .dark
        let modeBadge = themeStore.mode == .system ? "（跟随系统）" : (themeStore.mode == .dark ? "（夜晚）" : "（白日）")

        return HStack(spacing: 2) {
            Button {
                let next = themeStore.toggleDayNight(systemColorScheme: colorScheme, origin: .topTrailing)
                enqueueToast(text: next == .dark ? "已切换至夜晚模式" : "已切换至白日模式", isError: false)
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
            .buttonStyle(QuickTopBarIconButtonStyle())
            .overlay {
                RightClickActionOverlay {
                    themeStore.resetToSystem(origin: .topTrailing)
                    enqueueToast(text: "已恢复跟随系统外观", isError: false)
                }
            }
            .help("单击切换白日/夜晚 · 右键恢复跟随系统 \(modeBadge)")
            .accessibilityLabel("切换白日或夜晚模式，当前\(themeStore.mode.title)")
            .accessibilityAction(named: "恢复跟随系统") {
                themeStore.resetToSystem(origin: .topTrailing)
                enqueueToast(text: "已恢复跟随系统外观", isError: false)
            }

            Button {
                showingTopBarPreview = true
            } label: {
                Image(systemName: "eye")
                    .font(.system(size: 13.5, weight: .medium))
            }
            .buttonStyle(QuickTopBarIconButtonStyle())
            .help("实时预览 Finder 右键菜单")
            .accessibilityLabel("预览右键菜单")
        }
        .padding(2)
        .frame(height: QuickDesignTokens.Geometry.capsuleHeight)
        .quickGlassCapsule(interactive: true, glassID: "topbar-actions", glassNamespace: glassNS)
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
        .quickGlassCard(
            tier: .sidebar,
            cornerRadius: QuickRadii.shell,
            expandsWidth: false,
            glassID: "sidebar-shell",
            glassNamespace: glassNS
        )
        .padding(.leading, QuickDesignTokens.Geometry.sidebarInset)
        .padding(.bottom, QuickDesignTokens.Geometry.sidebarInset)
        .padding(.top, QuickDesignTokens.Geometry.titlebarHeight + 4)
    }

    private func sidebarRow(_ section: SettingsSection) -> some View {
        let isSelected = state.selectedSection == section
        let isHovered = hoveredSection == section

        return Button {
            selectSection(section)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13.5, weight: .medium))
                    .frame(width: 18, alignment: .center)
                    .foregroundStyle(isSelected ? tokens.selectionFg : (isHovered ? tokens.text : tokens.secondaryText))
                Text(section.title)
                    .font(.system(size: QuickDesignTokens.Typography.body, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(isSelected ? tokens.selectionFg : (isHovered ? tokens.text : tokens.text.opacity(0.88)))
                Spacer(minLength: 0)
            }
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .fill(tokens.selectionBg)
                        .matchedGeometryEffect(id: "sidebar-active-bg", in: sidebarNavNS)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous)
                        .fill(tokens.subtleControlBg)
                }
            }
            .overlay(alignment: .leading) {
                if isSelected {
                    RoundedRectangle(cornerRadius: QuickDesignTokens.Selection.indicatorCornerRadius, style: .continuous)
                        .fill(tokens.selectionIndicator)
                        .frame(width: QuickDesignTokens.Selection.indicatorWidth)
                        .padding(.vertical, QuickDesignTokens.Selection.indicatorVerticalInset)
                        .matchedGeometryEffect(id: "sidebar-active-bar", in: sidebarNavNS)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: QuickRadii.item, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                hoveredSection = section
            } else if hoveredSection == section {
                hoveredSection = nil
            }
        }
        .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isHovered)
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
                            .foregroundStyle(isSettingsActive ? tokens.selectionFg : tokens.text)
                            .opacity(isSettingsActive || isGearHovered ? 1.0 : 0.78)
                            .rotationEffect(.degrees(isGearHovered && !reduceMotion ? 35 : 0))
                            .animation(
                                QuickDesignTokens.Springs.gentle.animation(reduceMotion: reduceMotion),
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
                                ? tokens.selectionBg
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
                    .font(QuickDesignTokens.Typography.captionFont)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(tokens.secondaryText)

                Spacer(minLength: 2)

                Text("v\(updateManager.currentVersion)")
                    .font(QuickDesignTokens.Typography.monoFont)
                    .monospacedDigit()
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
            withAnimation(QuickDesignTokens.Springs.gentle.animation) {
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

    // MARK: - Dynamic Island Queue & Coalescing

    private func enqueueToast(text: String, isError: Bool) {
        let key = "\(isError ? "err" : "ok"):\(text)"

        // Coalesce identical consecutive toast currently displayed.
        if var active = currentToast, active.key == key {
            active.count += 1
            currentToast = active
            if isError {
                triggerErrorShake()
            }
            scheduleAutoAdvance(for: active)
            return
        }

        // Coalesce identical toast already waiting at the tail of the queue.
        if let lastIndex = pendingToasts.indices.last, pendingToasts[lastIndex].key == key {
            pendingToasts[lastIndex].count += 1
            return
        }

        let item = DynamicIslandToastItem(key: key, text: text, isError: isError)

        // Errors preempt non-error status messages immediately with shake feedback.
        if isError {
            if let existing = currentToast, !existing.isError {
                pendingToasts.insert(existing, at: 0)
            }
            presentToast(item)
            return
        }

        if currentToast == nil {
            presentToast(item)
        } else {
            pendingToasts.append(item)
        }
    }

    private func presentToast(_ item: DynamicIslandToastItem) {
        if reduceMotion {
            currentToast = item
        } else {
            withAnimation(QuickDesignTokens.Springs.bouncy.animation) {
                currentToast = item
            }
        }
        if item.isError {
            triggerErrorShake()
        }
        scheduleAutoAdvance(for: item)
    }

    private func scheduleAutoAdvance(for item: DynamicIslandToastItem) {
        toastDismissTask?.cancel()
        let holdMilliseconds = item.isError ? 4200 : (pendingToasts.isEmpty ? 2400 : 1700)
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(holdMilliseconds))
            guard !Task.isCancelled else { return }
            advanceOrDismissToast(currentID: item.id)
        }
    }

    private func advanceOrDismissToast(currentID: UUID) {
        guard currentToast?.id == currentID else { return }
        if !pendingToasts.isEmpty {
            let next = pendingToasts.removeFirst()
            presentToast(next)
        } else {
            if reduceMotion {
                currentToast = nil
            } else {
                withAnimation(QuickDesignTokens.Springs.snappy.animation) {
                    currentToast = nil
                }
            }
            if state.lastErrorMessage == nil {
                state.lastStatusMessage = "已就绪"
            }
        }
    }

    private func dismissCurrentToast() {
        toastDismissTask?.cancel()
        if currentToast?.isError == true {
            state.lastErrorMessage = nil
        }
        if !pendingToasts.isEmpty {
            let next = pendingToasts.removeFirst()
            presentToast(next)
        } else {
            if reduceMotion {
                currentToast = nil
            } else {
                withAnimation(QuickDesignTokens.Springs.snappy.animation) {
                    currentToast = nil
                }
            }
            state.lastStatusMessage = "已就绪"
        }
    }

    private func triggerErrorShake() {
        guard !reduceMotion else { return }
        withAnimation(.linear(duration: 0.30)) {
            errorShakeCount += 1
        }
    }

    private func dynamicIslandToast(toast: DynamicIslandToastItem, queuedCount: Int) -> some View {
        let shape = Capsule()
        let content = HStack(spacing: 8) {
            Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(toast.isError ? tokens.statusDangerFg : tokens.statusSuccessFg)
                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))

            Text(toast.text)
                .font(QuickDesignTokens.Typography.captionFont)
                .monospacedDigit()
                .foregroundStyle(tokens.toastText)
                .lineLimit(1)

            if toast.count > 1 {
                Text("×\(toast.count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .foregroundStyle(tokens.toastText.opacity(0.82))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Color.white.opacity(0.14), in: Capsule())
            }

            if queuedCount > 0 {
                Text("+\(queuedCount)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .foregroundStyle(tokens.accent)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(tokens.accent.opacity(0.20), in: Capsule())
            }

            Button {
                dismissCurrentToast()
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
        .fixedSize(horizontal: true, vertical: false)

        return Group {
            if reduceTransparency {
                content
                    .background(tokens.toastSolidBg, in: shape)
                    .overlay(shape.strokeBorder(tokens.toastBorder, lineWidth: QuickDesignTokens.Glass.capsule.innerBorderWidth))
            } else {
                let borderWidth = QuickDesignTokens.Glass.capsule.innerBorderWidth
                #if compiler(>=6.2)
                if #available(macOS 26.0, *) {
                    content
                        .glassEffect(.regular.tint(tokens.toastBg), in: shape)
                        .glassEffectID("dynamic-island", in: glassNS)
                        .overlay(
                            shape
                                .inset(by: borderWidth)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [tokens.toastHighlight, .clear],
                                        startPoint: .topLeading,
                                        endPoint: .center
                                    ),
                                    lineWidth: borderWidth
                                )
                        )
                        .overlay(shape.strokeBorder(tokens.toastBorder, lineWidth: borderWidth))
                } else {
                    legacyDynamicIsland(content, shape: shape)
                }
                #else
                legacyDynamicIsland(content, shape: shape)
                #endif
            }
        }
        .shadow(color: Color.black.opacity(tokens.isDark ? 0.45 : 0.22), radius: 14, x: 0, y: 6)
        .modifier(HorizontalShakeEffect(animatableData: toast.isError ? errorShakeCount : 0))
        .padding(.bottom, 14)
    }

    private func legacyDynamicIsland<V: View>(_ content: V, shape: Capsule) -> some View {
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(tokens.toastBg))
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
    }
}
