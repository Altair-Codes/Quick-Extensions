import AppKit
import SwiftUI

enum QuickRadii {
    static let shell: CGFloat = 14
    static let panel: CGFloat = 12
    static let item: CGFloat = 8
    static let small: CGFloat = 6
}

enum QuickGlassTier {
    case shell
    case panel
    case capsule
    case contentCard
}

enum FrostPillTone {
    case ice
    case green
    case orange
    case neutral
    case red

    func foreground(in tokens: QuickThemeTokens) -> Color {
        switch self {
        case .ice: return tokens.statusInfoFg
        case .green: return tokens.statusSuccessFg
        case .orange: return tokens.statusWarningFg
        case .neutral: return tokens.statusNeutralFg
        case .red: return tokens.statusDangerFg
        }
    }

    func background(in tokens: QuickThemeTokens) -> Color {
        switch self {
        case .ice: return tokens.statusInfoBg
        case .green: return tokens.statusSuccessBg
        case .orange: return tokens.statusWarningBg
        case .neutral: return tokens.statusNeutralBg
        case .red: return tokens.statusDangerBg
        }
    }
}

struct StatusPill: View {
    let text: String
    var tone: FrostPillTone = .ice
    var useLiquidGlass: Bool = false

    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let label = Text(text)
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tone.foreground(in: tokens))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)

        if useLiquidGlass, !reduceTransparency {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                label
                    .background(tone.background(in: tokens), in: Capsule())
                    .glassEffect(.regular, in: Capsule())
            } else {
                label.background(tone.background(in: tokens), in: Capsule())
            }
            #else
            label.background(tone.background(in: tokens), in: Capsule())
            #endif
        } else {
            label.background(tone.background(in: tokens), in: Capsule())
        }
    }
}

/// Multi-layer macOS 26 Liquid Glass surface with concentric continuous corners,
/// 1px diagonal top highlight, crisp outer hairline border, and full accessibility fallbacks.
struct QuickGlassCardModifier: ViewModifier {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    let tier: QuickGlassTier
    let cornerRadius: CGFloat
    let expandsWidth: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let borderColor = contrast == .increased ? tokens.glassBorderHighContrast : tokens.glassBorder
        let shadowOpacityMultiplier: Double = {
            switch tier {
            case .shell: return 1.0
            case .panel: return 0.72
            case .capsule: return 0.75
            case .contentCard: return 0.48
            }
        }()

        content
            .frame(maxWidth: expandsWidth ? .infinity : nil, alignment: .topLeading)
            .background {
                if reduceTransparency {
                    shape.fill(tier == .contentCard ? tokens.cardFill.opacity(1.0) : tokens.elevatedSurface)
                } else {
                    switch tier {
                    case .contentCard:
                        shape
                            .fill(tokens.cardFill)
                            .overlay(
                                shape.fill(
                                    LinearGradient(
                                        colors: tokens.glassSheenColors.map { $0.opacity(0.45) },
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            )
                    case .shell, .panel, .capsule:
                        shape
                            .fill(tokens.isDark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.regularMaterial))
                            .overlay(shape.fill(tintFillForTier))
                            .overlay(
                                shape.fill(
                                    LinearGradient(
                                        colors: tokens.glassSheenColors,
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            )
                    }
                }
            }
            .overlay(
                shape.strokeBorder(borderColor, lineWidth: 1)
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(
                                reduceTransparency
                                    ? 0
                                    : (tokens.isDark ? 0.18 : 0.85) * (tier == .contentCard ? 0.65 : 1.0)
                            ),
                            .clear
                        ],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
            )
            .shadow(
                color: tokens.glassShadow.opacity(shadowOpacityMultiplier),
                radius: tier == .shell ? 12 : (tier == .contentCard ? 8 : 10),
                x: 0,
                y: tier == .shell ? 5 : (tier == .contentCard ? 3 : 4)
            )
    }

    private var tintFillForTier: Color {
        switch tier {
        case .shell: return tokens.glassBg.opacity(tokens.isDark ? 0.55 : 0.52)
        case .panel: return tokens.glassElevatedBg.opacity(tokens.isDark ? 0.58 : 0.54)
        case .capsule: return tokens.glassCapsuleBg.opacity(tokens.isDark ? 0.56 : 0.52)
        case .contentCard: return tokens.cardFill
        }
    }
}

struct QuickGlassCapsuleModifier: ViewModifier {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var elevated: Bool = false

    func body(content: Content) -> some View {
        let shape = Capsule()
        let borderColor = contrast == .increased ? tokens.glassBorderHighContrast : tokens.glassBorder

        content
            .background {
                if reduceTransparency {
                    shape.fill(elevated ? tokens.elevatedSurface : tokens.surface)
                } else {
                    shape
                        .fill(tokens.isDark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.regularMaterial))
                        .overlay(shape.fill((elevated ? tokens.glassElevatedBg : tokens.glassCapsuleBg).opacity(0.62)))
                        .overlay(
                            shape.fill(
                                LinearGradient(
                                    colors: tokens.glassSheenColors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        )
                }
            }
            .overlay(shape.strokeBorder(borderColor, lineWidth: 1))
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(reduceTransparency ? 0 : (tokens.isDark ? 0.18 : 0.86)),
                            .clear
                        ],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
            )
            .shadow(
                color: tokens.glassShadow.opacity(elevated ? 0.95 : 0.72),
                radius: elevated ? 10 : 7,
                x: 0,
                y: elevated ? 4 : 2
            )
    }
}

/// Kept as the primary card modifier alias across existing views, now powered by multi-layer glass tokens.
struct FrostGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content.modifier(
            QuickGlassCardModifier(tier: .contentCard, cornerRadius: cornerRadius, expandsWidth: true)
        )
    }
}

struct FrostPrimaryPillButtonStyle: ButtonStyle {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tokens.onAccent.opacity(isEnabled ? 1.0 : 0.65))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                tokens.accent.opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1.0) : 0.45),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(tokens.isDark ? 0.24 : 0.34), .clear],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1.0)
            .animation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0.15), value: configuration.isPressed)
    }
}

struct FrostSecondaryPillButtonStyle: ButtonStyle {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tokens.text.opacity(isEnabled ? 1.0 : 0.45))
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .background(
                (configuration.isPressed ? tokens.subtleControlPressedBg : tokens.subtleControlBg)
                    .opacity(isEnabled ? 1.0 : 0.6),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    contrast == .increased ? tokens.glassBorderHighContrast : tokens.glassBorder,
                    lineWidth: 1
                )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1.0)
            .animation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0.15), value: configuration.isPressed)
    }
}

struct QuickTopBarIconButtonStyle: ButtonStyle {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    var size: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(tokens.text.opacity(isHovered || configuration.isPressed ? 1.0 : 0.80))
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    configuration.isPressed
                        ? tokens.subtleControlPressedBg
                        : (isHovered ? tokens.subtleControlBg : Color.clear)
                )
            )
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1.0)
            .animation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0.15), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

struct QuickSpringSegmentedPicker<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    var systemImage: ((Option) -> String?)?
    var expands: Bool = false

    @Namespace private var thumbNS
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option
                Button {
                    if selection != option {
                        if reduceMotion {
                            selection = option
                        } else {
                            withAnimation(.spring(duration: 0.35, bounce: 0.14)) {
                                selection = option
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let icon = systemImage?(option) {
                            Image(systemName: icon)
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text(title(option))
                            .font(.callout.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(isSelected ? tokens.text : tokens.secondaryText)
                    .padding(.horizontal, expands ? 8 : 11)
                    .frame(height: 28)
                    .frame(maxWidth: expands ? .infinity : nil)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(thumbFill)
                                .overlay(
                                    Capsule().strokeBorder(
                                        contrast == .increased ? tokens.glassBorderHighContrast : tokens.glassBorder,
                                        lineWidth: 1
                                    )
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(reduceTransparency ? 0 : (tokens.isDark ? 0.22 : 0.90)),
                                                .clear
                                            ],
                                            startPoint: .top,
                                            endPoint: .center
                                        ),
                                        lineWidth: 1
                                    )
                                )
                                .shadow(color: tokens.glassShadow.opacity(0.65), radius: 5, x: 0, y: 2)
                                .matchedGeometryEffect(id: "spring-segment-thumb", in: thumbNS)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .frame(height: 32)
        .background(
            reduceTransparency ? tokens.surface : tokens.subtleControlBg,
            in: Capsule()
        )
        .overlay(
            Capsule().strokeBorder(
                contrast == .increased ? tokens.glassBorderHighContrast : tokens.glassBorder,
                lineWidth: 1
            )
        )
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.14), value: selection)
    }

    private var thumbFill: Color {
        if tokens.isDark {
            return reduceTransparency ? tokens.elevatedSurface : Color.white.opacity(0.14)
        }
        return Color.white.opacity(reduceTransparency ? 1.0 : 0.94)
    }
}

extension View {
    func frostGlassCard(cornerRadius: CGFloat = QuickRadii.panel) -> some View {
        modifier(FrostGlassCardModifier(cornerRadius: cornerRadius))
    }

    func quickGlassCard(
        tier: QuickGlassTier = .shell,
        cornerRadius: CGFloat = QuickRadii.shell,
        expandsWidth: Bool = false
    ) -> some View {
        modifier(QuickGlassCardModifier(tier: tier, cornerRadius: cornerRadius, expandsWidth: expandsWidth))
    }

    func quickGlassCapsule(elevated: Bool = false) -> some View {
        modifier(QuickGlassCapsuleModifier(elevated: elevated))
    }
}

/// Transparent hit-tested view enabling native window dragging in custom 48pt titlebars.
struct WindowDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        DraggableNSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DraggableNSView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }
}

/// Intercepts right-clicks while letting left-clicks, hover, and accessibility pass straight through to SwiftUI.
struct RightClickActionOverlay: NSViewRepresentable {
    let onRightClick: () -> Void

    func makeNSView(context: Context) -> RightClickCatcherView {
        let view = RightClickCatcherView()
        view.onRightClick = onRightClick
        return view
    }

    func updateNSView(_ nsView: RightClickCatcherView, context: Context) {
        nsView.onRightClick = onRightClick
    }

    final class RightClickCatcherView: NSView {
        var onRightClick: (() -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard bounds.contains(convert(point, from: superview)) else {
                return nil
            }
            guard let eventType = NSApp.currentEvent?.type else {
                return nil
            }
            if eventType == .rightMouseDown || eventType == .rightMouseUp {
                return self
            }
            return nil
        }

        override func rightMouseDown(with event: NSEvent) {
            onRightClick?()
        }
    }
}

/// 锁定所属 NSWindow 的内容尺寸，禁止拖拽缩放与绿色全屏放大，同时可选配置 48pt 透明顶栏与红绿灯同轴对齐。
struct FixedWindowSizeEnforcer: NSViewRepresentable {
    let size: CGSize
    var transparentTitleBar48pt: Bool = false
    var appearance: NSAppearance?

    final class Coordinator {
        var configuredWindowID: ObjectIdentifier?
        var observers: [NSObjectProtocol] = []
        var isAdjustingButtons = false
        weak var observedWindow: NSWindow?

        deinit {
            let center = NotificationCenter.default
            for token in observers {
                center.removeObserver(token)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        scheduleApplyIfNeeded(for: view, coordinator: context.coordinator)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        scheduleApplyIfNeeded(for: nsView, coordinator: context.coordinator)
    }

    private func scheduleApplyIfNeeded(for view: NSView, coordinator: Coordinator) {
        let desiredSize = size
        let wantsTitleBar = transparentTitleBar48pt
        let desiredAppearance = appearance

        DispatchQueue.main.async {
            guard let window = view.window else { return }

            if window.appearance?.name != desiredAppearance?.name {
                window.appearance = desiredAppearance
            }

            let windowID = ObjectIdentifier(window)
            if coordinator.configuredWindowID != windowID {
                coordinator.configuredWindowID = windowID
                coordinator.observedWindow = window

                let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
                let targetSize: CGSize
                if let visibleFrame {
                    targetSize = CGSize(
                        width: min(desiredSize.width, max(640, visibleFrame.width - 24)),
                        height: min(desiredSize.height, max(520, visibleFrame.height - 24))
                    )
                } else {
                    targetSize = desiredSize
                }

                if wantsTitleBar {
                    window.styleMask.insert(.fullSizeContentView)
                    window.titlebarAppearsTransparent = true
                    window.titleVisibility = .hidden
                    window.isMovableByWindowBackground = false
                }

                window.styleMask.remove(.resizable)
                window.standardWindowButton(.zoomButton)?.isEnabled = false
                window.collectionBehavior.remove(.fullScreenPrimary)
                window.collectionBehavior.insert(.fullScreenNone)

                let currentFrame = window.frame
                let targetFrameSize = window.frameRect(forContentRect: CGRect(origin: .zero, size: targetSize)).size
                window.minSize = targetFrameSize
                window.maxSize = targetFrameSize

                if abs(currentFrame.width - targetFrameSize.width) > 1
                    || abs(currentFrame.height - targetFrameSize.height) > 1 {
                    let topLeftY = currentFrame.maxY
                    var nextOrigin = CGPoint(x: currentFrame.minX, y: topLeftY - targetFrameSize.height)
                    if let visibleFrame {
                        let outOfBounds = nextOrigin.x < visibleFrame.minX
                            || nextOrigin.x + targetFrameSize.width > visibleFrame.maxX
                            || nextOrigin.y < visibleFrame.minY
                            || topLeftY > visibleFrame.maxY
                        if outOfBounds {
                            nextOrigin = CGPoint(
                                x: visibleFrame.midX - targetFrameSize.width / 2,
                                y: visibleFrame.midY - targetFrameSize.height / 2
                            )
                        }
                    }
                    let nextFrame = CGRect(origin: nextOrigin, size: targetFrameSize)
                    window.setFrame(nextFrame, display: true, animate: false)
                }

                if wantsTitleBar {
                    Self.installTrafficLightObservers(window: window, coordinator: coordinator)
                }
            }

            if wantsTitleBar {
                Self.alignTrafficLights(in: window, coordinator: coordinator)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak window] in
                    guard let window else { return }
                    Self.alignTrafficLights(in: window, coordinator: coordinator)
                }
            }
        }
    }

    private static func installTrafficLightObservers(window: NSWindow, coordinator: Coordinator) {
        let center = NotificationCenter.default
        for token in coordinator.observers {
            center.removeObserver(token)
        }
        coordinator.observers.removeAll()

        let names: [Notification.Name] = [
            NSWindow.didResizeNotification,
            NSWindow.didBecomeKeyNotification,
            NSWindow.didResignKeyNotification,
            NSWindow.didDeminiaturizeNotification,
        ]
        for name in names {
            let token = center.addObserver(forName: name, object: window, queue: .main) { [weak window] _ in
                guard let window else { return }
                Self.alignTrafficLights(in: window, coordinator: coordinator)
            }
            coordinator.observers.append(token)
        }

        if let closeButton = window.standardWindowButton(.closeButton),
           let titlebarView = closeButton.superview {
            titlebarView.postsFrameChangedNotifications = true
            let tbToken = center.addObserver(
                forName: NSView.frameDidChangeNotification,
                object: titlebarView,
                queue: .main
            ) { [weak window] _ in
                guard let window else { return }
                Self.alignTrafficLights(in: window, coordinator: coordinator)
            }
            coordinator.observers.append(tbToken)

            if let containerView = titlebarView.superview {
                containerView.postsFrameChangedNotifications = true
                let contToken = center.addObserver(
                    forName: NSView.frameDidChangeNotification,
                    object: containerView,
                    queue: .main
                ) { [weak window] _ in
                    guard let window else { return }
                    Self.alignTrafficLights(in: window, coordinator: coordinator)
                }
                coordinator.observers.append(contToken)
            }
        }
    }

    /// 将系统红绿灯垂直中轴精准对齐至顶栏 48pt 的 centerY = 24pt，左侧留出 16pt 安全边距。
    static func alignTrafficLights(in window: NSWindow, coordinator: Coordinator) {
        guard !coordinator.isAdjustingButtons,
              let closeButton = window.standardWindowButton(.closeButton),
              let miniButton = window.standardWindowButton(.miniaturizeButton),
              let zoomButton = window.standardWindowButton(.zoomButton),
              let titlebarView = closeButton.superview else {
            return
        }

        coordinator.isAdjustingButtons = true
        defer { coordinator.isAdjustingButtons = false }

        let targetTopBarHeight: CGFloat = 48.0
        let targetCenterYFromTop: CGFloat = 24.0
        let targetStartX: CGFloat = 16.0

        if let containerView = titlebarView.superview,
           let frameView = containerView.superview {
            let frameBounds = frameView.bounds
            let desiredContainerOriginY: CGFloat = frameView.isFlipped
                ? 0
                : frameBounds.height - targetTopBarHeight

            if abs(containerView.frame.height - targetTopBarHeight) > 0.5
                || abs(containerView.frame.origin.y - desiredContainerOriginY) > 0.5 {
                var cFrame = containerView.frame
                cFrame.size.height = targetTopBarHeight
                cFrame.origin.y = desiredContainerOriginY
                containerView.frame = cFrame
            }

            if abs(titlebarView.frame.height - targetTopBarHeight) > 0.5 {
                var tFrame = titlebarView.frame
                tFrame.size.height = targetTopBarHeight
                tFrame.origin.y = containerView.isFlipped ? 0 : (containerView.bounds.height - targetTopBarHeight)
                titlebarView.frame = tFrame
            }
        }

        let spacing: CGFloat = {
            let measured = miniButton.frame.minX - closeButton.frame.minX
            return measured >= 16 && measured <= 26 ? measured : 20
        }()

        let buttons: [NSButton] = [closeButton, miniButton, zoomButton]
        let viewHeight = titlebarView.bounds.height
        for (idx, button) in buttons.enumerated() {
            var frame = button.frame
            let targetX = targetStartX + CGFloat(idx) * spacing
            let targetY: CGFloat = titlebarView.isFlipped
                ? (targetCenterYFromTop - frame.height / 2.0)
                : (viewHeight - targetCenterYFromTop - frame.height / 2.0)

            if abs(frame.origin.x - targetX) > 0.5 || abs(frame.origin.y - targetY) > 0.5 {
                frame.origin.x = targetX
                frame.origin.y = targetY
                button.setFrameOrigin(frame.origin)
            }
        }
    }
}

/// Syncs `window.appearance` for auxiliary windows (FileInfo / QuickAction) without locking size.
struct WindowAppearanceSync: NSViewRepresentable {
    let appearance: NSAppearance?

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        apply(view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        apply(nsView)
    }

    private func apply(_ view: NSView) {
        let desired = appearance
        DispatchQueue.main.async {
            if let window = view.window, window.appearance?.name != desired?.name {
                window.appearance = desired
            }
        }
    }
}

/// 隐藏所属窗口视图树中的所有 macOS NSScrollView 滚动条轨道，同时保持滚轮与触控板滚动可用。
struct ScrollBarHider<Trigger: Equatable>: NSViewRepresentable {
    let trigger: Trigger

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        scheduleHide(for: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        scheduleHide(for: nsView)
    }

    private func scheduleHide(for view: NSView) {
        DispatchQueue.main.async {
            hideScrollBars(in: view.window?.contentView)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            hideScrollBars(in: view.window?.contentView)
        }
    }

    private func hideScrollBars(in root: NSView?) {
        guard let root else { return }
        var stack: [NSView] = [root]
        while let current = stack.popLast() {
            if let scrollView = current as? NSScrollView {
                if scrollView.hasVerticalScroller {
                    scrollView.hasVerticalScroller = false
                }
                if scrollView.hasHorizontalScroller {
                    scrollView.hasHorizontalScroller = false
                }
                if !scrollView.autohidesScrollers {
                    scrollView.autohidesScrollers = true
                }
            }
            stack.append(contentsOf: current.subviews)
        }
    }
}

extension View {
    func hideMacOSScrollBars<T: Equatable>(trigger: T) -> some View {
        background(ScrollBarHider(trigger: trigger))
    }
}
