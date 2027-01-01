import AppKit
import SwiftUI

enum QuickRadii {
    static let shell: CGFloat = QuickDesignTokens.Radii.shell
    static let panel: CGFloat = QuickDesignTokens.Radii.panel
    static let item: CGFloat = QuickDesignTokens.Radii.item
    static let small: CGFloat = QuickDesignTokens.Radii.sm
    static let pill: CGFloat = QuickDesignTokens.Radii.pill
}

enum QuickGlassTier {
    case capsule
    case sidebar
    case popover
    case contentCard

    var tokenTier: QuickDesignTokens.GlassTier? {
        switch self {
        case .capsule: return .capsule
        case .sidebar: return .sidebar
        case .popover: return .popover
        case .contentCard: return nil
        }
    }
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

    func border(in tokens: QuickThemeTokens) -> Color {
        switch self {
        case .ice: return tokens.statusInfoBorder
        case .green: return tokens.statusSuccessBorder
        case .orange: return tokens.statusWarningBorder
        case .neutral: return tokens.borderHairline
        case .red: return tokens.statusDangerBorder
        }
    }
}

/// Exception-only status badge (v2.0 contract: avoid for normal states or plain counts).
struct StatusPill: View {
    let text: String
    var tone: FrostPillTone = .ice
    var useLiquidGlass: Bool = false

    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let label = Text(text)
            .font(QuickDesignTokens.Typography.captionFont)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tone.foreground(in: tokens))
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)

        if useLiquidGlass, !reduceTransparency {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                label
                    .glassEffect(.regular.tint(tone.background(in: tokens)), in: Capsule())
            } else {
                label
                    .background(tone.background(in: tokens), in: Capsule())
                    .overlay(Capsule().strokeBorder(tone.border(in: tokens), lineWidth: 0.75))
            }
            #else
            label
                .background(tone.background(in: tokens), in: Capsule())
                .overlay(Capsule().strokeBorder(tone.border(in: tokens), lineWidth: 0.75))
            #endif
        } else {
            label
                .background(tone.background(in: tokens), in: Capsule())
                .overlay(Capsule().strokeBorder(tone.border(in: tokens), lineWidth: 0.75))
        }
    }
}

/// Wraps macOS 26 `GlassEffectContainer` when available and transparency is enabled;
/// transparently renders its children on macOS 14–15 or under Reduce Transparency.
struct QuickGlassEffectContainer<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), !reduceTransparency {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// Multi-tier Liquid Glass & Material surface driven by `QuickDesignTokens`.
/// - `.capsule` / `.sidebar` / `.popover`: true macOS 26 `.glassEffect` (+ optional `glassEffectID` morphing)
///   with smooth fallback to `.ultraThinMaterial` / `.thinMaterial` / `.regularMaterial` on macOS 14–15.
/// - `.contentCard`: crisp `.regularMaterial` + restrained elevated tint (no muddy gray sheen),
///   cleanly contrasting against `#F5F5F7` light canvas and two-step dark surfaces.
struct QuickGlassCardModifier: ViewModifier {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    let tier: QuickGlassTier
    let cornerRadius: CGFloat
    let expandsWidth: Bool
    var glassID: String?
    var glassNamespace: Namespace.ID?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let sizedContent = content
            .frame(maxWidth: expandsWidth ? .infinity : nil, alignment: .topLeading)

        if let tokenTier = tier.tokenTier {
            let spec = tokens.glassSpec(for: tokenTier)
            let borderWidth = spec.innerBorderWidth
            let borderColor = tokens.palette.borderBaseRGB.color(
                opacity: spec.borderOpacity(
                    isDark: tokens.isDark,
                    highContrast: contrast == .increased,
                    reducedTransparency: reduceTransparency
                )
            )
            let highlightOpacity = spec.topHighlightOpacity(
                isDark: tokens.isDark,
                reducedTransparency: reduceTransparency
            )
            let rimOpacity = spec.rimHighlightOpacity(
                isDark: tokens.isDark,
                reducedTransparency: reduceTransparency
            )
            let shadowColor = Color.black.opacity(spec.shadowOpacity(isDark: tokens.isDark))

            if reduceTransparency {
                sizedContent
                    .background(spec.reducedTransparencyFill(palette: tokens.palette), in: shape)
                    .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
                    .shadow(color: shadowColor.opacity(0.65), radius: spec.shadowRadius, x: 0, y: spec.shadowY)
            } else {
                #if compiler(>=6.2)
                if #available(macOS 26.0, *) {
                    let glassTintOpacity = tokenTier == .popover
                        ? (tokens.isDark ? 0.44 : 0.46)
                        : (tokenTier == .sidebar ? (tokens.isDark ? 0.34 : 0.28) : (tokens.isDark ? 0.20 : 0.16))
                    let glassTint = tokens.palette.tintColor(for: spec.tintRole, opacity: glassTintOpacity)
                    let baseGlass: Glass = spec.macOS26Interactive
                        ? .regular.tint(glassTint).interactive()
                        : .regular.tint(glassTint)

                    applyGlassIDIfPresent(
                        sizedContent
                            .glassEffect(baseGlass, in: shape)
                            .overlay(
                                shape
                                    .inset(by: borderWidth)
                                    .strokeBorder(Color.white.opacity(rimOpacity), lineWidth: borderWidth)
                            )
                            .overlay(
                                shape
                                    .inset(by: borderWidth)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color.white.opacity(highlightOpacity), .clear],
                                            startPoint: .topLeading,
                                            endPoint: .center
                                        ),
                                        lineWidth: borderWidth
                                    )
                            )
                            .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
                            .shadow(color: shadowColor.opacity(0.86), radius: spec.shadowRadius, x: 0, y: spec.shadowY)
                    )
                } else {
                    legacyMaterialSurface(
                        sizedContent,
                        shape: shape,
                        spec: spec,
                        borderColor: borderColor,
                        rimOpacity: rimOpacity,
                        highlightOpacity: highlightOpacity,
                        shadowColor: shadowColor
                    )
                }
                #else
                legacyMaterialSurface(
                    sizedContent,
                    shape: shape,
                    spec: spec,
                    borderColor: borderColor,
                    rimOpacity: rimOpacity,
                    highlightOpacity: highlightOpacity,
                    shadowColor: shadowColor
                )
                #endif
            }
        } else {
            // .contentCard: genuine .regularMaterial layered with restrained elevated tint
            // (crisp #FFFFFF elevated over #F5F5F7 light canvas, and stepped #252932 over #121418 dark canvas).
            let cardBorder = contrast == .increased
                ? tokens.glassBorderHighContrast
                : tokens.borderHairline

            sizedContent
                .background {
                    if reduceTransparency {
                        shape.fill(tokens.elevatedSurface)
                    } else {
                        shape
                            .fill(.regularMaterial)
                            .overlay(
                                shape.fill(tokens.elevatedSurface.opacity(tokens.isDark ? 0.84 : 0.90))
                            )
                    }
                }
                .overlay(shape.strokeBorder(cardBorder, lineWidth: 1))
                .shadow(
                    color: Color.black.opacity(tokens.isDark ? 0.24 : 0.055),
                    radius: tokens.isDark ? 10 : 7,
                    x: 0,
                    y: tokens.isDark ? 4 : 2
                )
        }
    }

    @ViewBuilder
    private func legacyMaterialSurface<V: View>(
        _ view: V,
        shape: RoundedRectangle,
        spec: QuickDesignTokens.GlassTierSpec,
        borderColor: Color,
        rimOpacity: Double,
        highlightOpacity: Double,
        shadowColor: Color
    ) -> some View {
        let borderWidth = spec.innerBorderWidth
        view
            .background {
                shape
                    .fill(spec.material(isDark: tokens.isDark))
                    .overlay(
                        shape.fill(
                            tokens.palette.tintColor(
                                for: spec.tintRole,
                                opacity: spec.tintOpacity(isDark: tokens.isDark)
                            )
                        )
                    )
            }
            .overlay(
                shape
                    .inset(by: borderWidth)
                    .strokeBorder(Color.white.opacity(rimOpacity), lineWidth: borderWidth)
            )
            .overlay(
                shape
                    .inset(by: borderWidth)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(highlightOpacity), .clear],
                            startPoint: .topLeading,
                            endPoint: .center
                        ),
                        lineWidth: borderWidth
                    )
            )
            .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
            .shadow(color: shadowColor, radius: spec.shadowRadius, x: 0, y: spec.shadowY)
    }

    #if compiler(>=6.2)
    @available(macOS 26.0, *)
    @ViewBuilder
    private func applyGlassIDIfPresent<V: View>(_ view: V) -> some View {
        if let glassID, let glassNamespace {
            view.glassEffectID(glassID, in: glassNamespace)
        } else {
            view
        }
    }
    #endif
}

struct QuickGlassCapsuleModifier: ViewModifier {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var elevated: Bool = false
    var interactive: Bool = true
    var glassID: String?
    var glassNamespace: Namespace.ID?

    func body(content: Content) -> some View {
        let shape = Capsule()
        let spec = tokens.glassSpec(for: elevated ? .popover : .capsule)
        let borderWidth = spec.innerBorderWidth
        let borderColor = tokens.palette.borderBaseRGB.color(
            opacity: spec.borderOpacity(
                isDark: tokens.isDark,
                highContrast: contrast == .increased,
                reducedTransparency: reduceTransparency
            )
        )
        let highlightOpacity = spec.topHighlightOpacity(
            isDark: tokens.isDark,
            reducedTransparency: reduceTransparency
        )
        let rimOpacity = spec.rimHighlightOpacity(
            isDark: tokens.isDark,
            reducedTransparency: reduceTransparency
        )
        let shadowColor = Color.black.opacity(spec.shadowOpacity(isDark: tokens.isDark))

        if reduceTransparency {
            content
                .background(spec.reducedTransparencyFill(palette: tokens.palette), in: shape)
                .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
                .shadow(color: shadowColor.opacity(0.6), radius: spec.shadowRadius, x: 0, y: spec.shadowY)
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                let tintOpacity = elevated
                    ? (tokens.isDark ? 0.36 : 0.34)
                    : (tokens.isDark ? 0.22 : 0.18)
                let tintColor = tokens.palette.tintColor(for: spec.tintRole, opacity: tintOpacity)
                let glass: Glass = interactive
                    ? .regular.tint(tintColor).interactive()
                    : .regular.tint(tintColor)

                applyGlassIDIfPresent(
                    content
                        .glassEffect(glass, in: shape)
                        .overlay(
                            shape
                                .inset(by: borderWidth)
                                .strokeBorder(Color.white.opacity(rimOpacity), lineWidth: borderWidth)
                        )
                        .overlay(
                            shape
                                .inset(by: borderWidth)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(highlightOpacity), .clear],
                                        startPoint: .topLeading,
                                        endPoint: .center
                                    ),
                                    lineWidth: borderWidth
                                )
                        )
                        .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
                        .shadow(color: shadowColor.opacity(0.84), radius: spec.shadowRadius, x: 0, y: spec.shadowY)
                )
            } else {
                legacyCapsule(
                    content,
                    shape: shape,
                    spec: spec,
                    borderColor: borderColor,
                    rimOpacity: rimOpacity,
                    highlightOpacity: highlightOpacity,
                    shadowColor: shadowColor
                )
            }
            #else
            legacyCapsule(
                content,
                shape: shape,
                spec: spec,
                borderColor: borderColor,
                rimOpacity: rimOpacity,
                highlightOpacity: highlightOpacity,
                shadowColor: shadowColor
            )
            #endif
        }
    }

    @ViewBuilder
    private func legacyCapsule<V: View>(
        _ view: V,
        shape: Capsule,
        spec: QuickDesignTokens.GlassTierSpec,
        borderColor: Color,
        rimOpacity: Double,
        highlightOpacity: Double,
        shadowColor: Color
    ) -> some View {
        let borderWidth = spec.innerBorderWidth
        view
            .background {
                shape
                    .fill(spec.material(isDark: tokens.isDark))
                    .overlay(
                        shape.fill(
                            tokens.palette.tintColor(
                                for: spec.tintRole,
                                opacity: spec.tintOpacity(isDark: tokens.isDark)
                            )
                        )
                    )
            }
            .overlay(
                shape
                    .inset(by: borderWidth)
                    .strokeBorder(Color.white.opacity(rimOpacity), lineWidth: borderWidth)
            )
            .overlay(
                shape
                    .inset(by: borderWidth)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(highlightOpacity), .clear],
                            startPoint: .topLeading,
                            endPoint: .center
                        ),
                        lineWidth: borderWidth
                    )
            )
            .overlay(shape.strokeBorder(borderColor, lineWidth: borderWidth))
            .shadow(color: shadowColor, radius: spec.shadowRadius, x: 0, y: spec.shadowY)
    }

    #if compiler(>=6.2)
    @available(macOS 26.0, *)
    @ViewBuilder
    private func applyGlassIDIfPresent<V: View>(_ view: V) -> some View {
        if let glassID, let glassNamespace {
            view.glassEffectID(glassID, in: glassNamespace)
        } else {
            view
        }
    }
    #endif
}

/// Primary elevated content card modifier powered by `QuickDesignTokens`.
struct FrostGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content.modifier(
            QuickGlassCardModifier(tier: .contentCard, cornerRadius: cornerRadius, expandsWidth: true)
        )
    }
}

/// Subtle hover elevation micro-interaction for clickable overview/entry cards.
struct QuickCardHoverLiftModifier: ViewModifier {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    var cornerRadius: CGFloat = QuickRadii.panel

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .overlay(
                shape.strokeBorder(
                    isHovered ? tokens.accent.opacity(tokens.isDark ? 0.36 : 0.28) : Color.clear,
                    lineWidth: 1
                )
            )
            .offset(y: isHovered && !reduceMotion ? -2 : 0)
            .shadow(
                color: isHovered ? tokens.accent.opacity(tokens.isDark ? 0.14 : 0.08) : .clear,
                radius: isHovered ? 12 : 0,
                x: 0,
                y: isHovered ? 4 : 0
            )
            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

/// Horizontal shake effect for error feedback (default `4pt × 2` from `QuickDesignTokens.Motion`).
struct HorizontalShakeEffect: GeometryEffect {
    var amplitude: CGFloat = QuickDesignTokens.Motion.errorShakeOffset
    var shakesPerUnit: Int = QuickDesignTokens.Motion.errorShakeCount
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let translation = amplitude * sin(animatableData * .pi * 2 * CGFloat(shakesPerUnit))
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

/// Crisp 2pt accent insertion indicator line with leading dot for drag-and-drop list reordering.
struct ReorderInsertionLine: View {
    @Environment(\.quickSuiteTokens) private var tokens

    var body: some View {
        HStack(spacing: 0) {
            Circle()
                .fill(tokens.accent)
                .frame(width: 6, height: 6)
            Rectangle()
                .fill(tokens.accent)
                .frame(height: 2)
        }
        .padding(.horizontal, 8)
        .allowsHitTesting(false)
    }
}

struct FrostPrimaryPillButtonStyle: ButtonStyle {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let bgColor: Color = {
            if !isEnabled { return tokens.accent.opacity(0.45) }
            if configuration.isPressed { return tokens.accentHover }
            return isHovered ? tokens.accentHover : tokens.accent
        }()

        configuration.label
            .font(QuickDesignTokens.Typography.bodyMediumFont)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tokens.onAccent.opacity(isEnabled ? 1.0 : 0.65))
            .padding(.horizontal, 14)
            .frame(minHeight: 30)
            .background(bgColor, in: Capsule())
            .overlay(
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(tokens.isDark ? 0.22 : 0.30), .clear],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? QuickDesignTokens.Motion.pressScale : 1.0)
            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

struct FrostSecondaryPillButtonStyle: ButtonStyle {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let bgColor: Color = {
            if !isEnabled { return tokens.subtleControlBg.opacity(0.6) }
            if configuration.isPressed { return tokens.subtleControlPressedBg }
            return isHovered ? tokens.subtleControlPressedBg.opacity(0.85) : tokens.subtleControlBg
        }()

        configuration.label
            .font(QuickDesignTokens.Typography.bodyMediumFont)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tokens.text.opacity(isEnabled ? 1.0 : 0.45))
            .padding(.horizontal, 13)
            .frame(minHeight: 30)
            .background(bgColor, in: Capsule())
            .overlay(
                Capsule().strokeBorder(
                    contrast == .increased ? tokens.glassBorderHighContrast : tokens.borderControl,
                    lineWidth: 1
                )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? QuickDesignTokens.Motion.pressScale : 1.0)
            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

struct QuickTopBarIconButtonStyle: ButtonStyle {
    @Environment(\.quickSuiteTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    var size: CGFloat = QuickDesignTokens.Geometry.capsuleButtonSize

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
            .scaleEffect(configuration.isPressed && !reduceMotion ? QuickDesignTokens.Motion.pressScale : 1.0)
            .animation(QuickDesignTokens.Springs.snappy.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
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
                            withAnimation(QuickDesignTokens.Springs.gentle.animation) {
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
                            .font(.system(size: QuickDesignTokens.Typography.body, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundStyle(isSelected ? tokens.text : tokens.secondaryText)
                    .padding(.horizontal, expands ? 8 : 11)
                    .frame(height: QuickDesignTokens.Geometry.capsuleButtonSize)
                    .frame(maxWidth: expands ? .infinity : nil)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(thumbFill)
                                .overlay(
                                    Capsule().strokeBorder(
                                        contrast == .increased ? tokens.glassBorderHighContrast : tokens.borderHairline,
                                        lineWidth: 1
                                    )
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(reduceTransparency ? 0 : (tokens.isDark ? 0.20 : 0.88)),
                                                .clear
                                            ],
                                            startPoint: .top,
                                            endPoint: .center
                                        ),
                                        lineWidth: 1
                                    )
                                )
                                .shadow(color: Color.black.opacity(tokens.isDark ? 0.28 : 0.08), radius: 4, x: 0, y: 1.5)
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
        .frame(height: QuickDesignTokens.Geometry.formControlHeight)
        .background(
            reduceTransparency ? tokens.surface : tokens.subtleControlBg,
            in: Capsule()
        )
        .overlay(
            Capsule().strokeBorder(
                contrast == .increased ? tokens.glassBorderHighContrast : tokens.borderHairline,
                lineWidth: 1
            )
        )
        .animation(QuickDesignTokens.Springs.gentle.animation(reduceMotion: reduceMotion), value: selection)
    }

    private var thumbFill: Color {
        if tokens.isDark {
            return reduceTransparency ? tokens.elevatedSurface : tokens.elevatedSurface.opacity(0.92)
        }
        return tokens.elevatedSurface.opacity(reduceTransparency ? 1.0 : 0.96)
    }
}

extension View {
    func frostGlassCard(cornerRadius: CGFloat = QuickRadii.panel) -> some View {
        modifier(FrostGlassCardModifier(cornerRadius: cornerRadius))
    }

    func quickGlassCard(
        tier: QuickGlassTier = .sidebar,
        cornerRadius: CGFloat = QuickRadii.shell,
        expandsWidth: Bool = false,
        glassID: String? = nil,
        glassNamespace: Namespace.ID? = nil
    ) -> some View {
        modifier(
            QuickGlassCardModifier(
                tier: tier,
                cornerRadius: cornerRadius,
                expandsWidth: expandsWidth,
                glassID: glassID,
                glassNamespace: glassNamespace
            )
        )
    }

    func quickGlassCapsule(
        elevated: Bool = false,
        interactive: Bool = true,
        glassID: String? = nil,
        glassNamespace: Namespace.ID? = nil
    ) -> some View {
        modifier(
            QuickGlassCapsuleModifier(
                elevated: elevated,
                interactive: interactive,
                glassID: glassID,
                glassNamespace: glassNamespace
            )
        )
    }

    func quickCardHoverLift(cornerRadius: CGFloat = QuickRadii.panel) -> some View {
        modifier(QuickCardHoverLiftModifier(cornerRadius: cornerRadius))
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

/// Configures the main NSWindow for free resizing (`minSize` 960×640, default 1080×720)
/// while keeping the 48pt transparent titlebar and coaxial traffic light alignment (`centerY = 24pt`).
struct MainWindowConfigurator: NSViewRepresentable {
    let defaultSize: CGSize
    let minSize: CGSize
    var transparentTitleBar48pt: Bool = true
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
        let desiredDefault = defaultSize
        let desiredMin = minSize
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

                if wantsTitleBar {
                    window.styleMask.insert(.fullSizeContentView)
                    window.titlebarAppearsTransparent = true
                    window.titleVisibility = .hidden
                    window.isMovableByWindowBackground = false
                }

                // Allow smooth free resizing and native zoom/fullscreen while enforcing comfortable minimums.
                window.styleMask.insert(.resizable)
                window.standardWindowButton(.zoomButton)?.isEnabled = true
                window.collectionBehavior.remove(.fullScreenNone)

                let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
                let effectiveMin: CGSize = {
                    if let visibleFrame {
                        return CGSize(
                            width: min(desiredMin.width, max(640, visibleFrame.width - 24)),
                            height: min(desiredMin.height, max(520, visibleFrame.height - 24))
                        )
                    }
                    return desiredMin
                }()
                let effectiveDefault: CGSize = {
                    if let visibleFrame {
                        return CGSize(
                            width: min(desiredDefault.width, max(effectiveMin.width, visibleFrame.width - 24)),
                            height: min(desiredDefault.height, max(effectiveMin.height, visibleFrame.height - 24))
                        )
                    }
                    return desiredDefault
                }()

                let minFrameSize = window.frameRect(forContentRect: CGRect(origin: .zero, size: effectiveMin)).size
                window.minSize = minFrameSize
                window.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

                let currentFrame = window.frame
                let defaultFrameSize = window.frameRect(forContentRect: CGRect(origin: .zero, size: effectiveDefault)).size
                if currentFrame.width < minFrameSize.width - 1 || currentFrame.height < minFrameSize.height - 1 {
                    let topLeftY = currentFrame.maxY
                    var nextOrigin = CGPoint(x: currentFrame.minX, y: topLeftY - defaultFrameSize.height)
                    if let visibleFrame {
                        let outOfBounds = nextOrigin.x < visibleFrame.minX
                            || nextOrigin.x + defaultFrameSize.width > visibleFrame.maxX
                            || nextOrigin.y < visibleFrame.minY
                            || topLeftY > visibleFrame.maxY
                        if outOfBounds {
                            nextOrigin = CGPoint(
                                x: visibleFrame.midX - defaultFrameSize.width / 2,
                                y: visibleFrame.midY - defaultFrameSize.height / 2
                            )
                        }
                    }
                    window.setFrame(CGRect(origin: nextOrigin, size: defaultFrameSize), display: true, animate: false)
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
            NSWindow.didExitFullScreenNotification,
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

    /// Aligns macOS traffic lights coaxially to `centerY = 24pt` inside the `48pt` transparent titlebar.
    static func alignTrafficLights(in window: NSWindow, coordinator: Coordinator) {
        guard !coordinator.isAdjustingButtons,
              !window.styleMask.contains(.fullScreen),
              let closeButton = window.standardWindowButton(.closeButton),
              let miniButton = window.standardWindowButton(.miniaturizeButton),
              let zoomButton = window.standardWindowButton(.zoomButton),
              let titlebarView = closeButton.superview else {
            return
        }

        coordinator.isAdjustingButtons = true
        defer { coordinator.isAdjustingButtons = false }

        let targetTopBarHeight = QuickDesignTokens.Geometry.titlebarHeight
        let targetCenterYFromTop = QuickDesignTokens.Geometry.trafficLightCenterY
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
