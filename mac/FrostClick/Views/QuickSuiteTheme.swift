import AppKit
import Observation
import SwiftUI

public enum QuickThemeMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case light
    case system
    case dark

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .light: return "白日"
        case .system: return "跟随系统"
        case .dark: return "夜晚"
        }
    }

    public var systemImage: String {
        switch self {
        case .light: return "sun.max"
        case .system: return "circle.lefthalf.filled"
        case .dark: return "moon"
        }
    }
}

public enum QuickThemePresetID: String, CaseIterable, Identifiable, Codable, Sendable {
    case classic
    case paperBasalt = "paper-basalt"
    case mossPine = "moss-pine"
    case glacierTide = "glacier-tide"

    public var id: String { rawValue }

    public var tokenPresetID: QuickDesignTokens.PresetID {
        switch self {
        case .classic: return .classic
        case .paperBasalt: return .paperBasalt
        case .mossPine: return .mossPine
        case .glacierTide: return .glacierTide
        }
    }

    public var title: String {
        tokenPresetID.displayName
    }

    public var subtitle: String {
        switch self {
        case .classic: return "柔灰纸面与两档炭灰 · 家族青蓝"
        case .paperBasalt: return "护眼暖白桦木与温润玄武"
        case .mossPine: return "季风青苔与松林静谧深夜"
        case .glacierTide: return "清透冰岩浅蓝与深海暗潮"
        }
    }

    public var palette: QuickThemePalette {
        QuickThemePalette(
            light: QuickThemeColorSet(palette: QuickDesignTokens.palette(for: tokenPresetID, isDark: false)),
            dark: QuickThemeColorSet(palette: QuickDesignTokens.palette(for: tokenPresetID, isDark: true))
        )
    }

    public func designPalette(isDark: Bool) -> QuickDesignTokens.Palette {
        QuickDesignTokens.palette(for: tokenPresetID, isDark: isDark)
    }
}

public struct QuickThemeRGB: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(rgb: QuickDesignTokens.RGB) {
        self.red = rgb.red
        self.green = rgb.green
        self.blue = rgb.blue
    }

    public init(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.red = Double((value & 0xFF0000) >> 16) / 255.0
        self.green = Double((value & 0x00FF00) >> 8) / 255.0
        self.blue = Double(value & 0x0000FF) / 255.0
    }

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public var relativeLuminance: Double {
        func linearize(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
    }

    public func contrastRatio(with other: QuickThemeRGB) -> Double {
        let l1 = max(relativeLuminance, other.relativeLuminance)
        let l2 = min(relativeLuminance, other.relativeLuminance)
        return (l1 + 0.05) / (l2 + 0.05)
    }

    public func mixed(with other: QuickThemeRGB, fraction: Double) -> QuickThemeRGB {
        let t = min(max(fraction, 0), 1)
        return QuickThemeRGB(
            red: red + (other.red - red) * t,
            green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t
        )
    }

    public func color(opacity: Double = 1.0) -> Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

public struct QuickThemeColorSet: Equatable, Sendable {
    public let palette: QuickDesignTokens.Palette

    public init(palette: QuickDesignTokens.Palette) {
        self.palette = palette
    }

    public var canvasHex: String { palette.canvasHex }
    public var surfaceHex: String { palette.surfaceHex }
    public var elevatedHex: String { palette.elevatedHex }
    public var sidebarHex: String { palette.sidebarHex }
    public var accentHex: String { palette.accentHex }
    public var onAccentHex: String { palette.onAccentHex }
    public var textHex: String { palette.textHex }

    public var canvasRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.canvasRGB) }
    public var surfaceRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.surfaceRGB) }
    public var elevatedRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.elevatedRGB) }
    public var sidebarRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.sidebarRGB) }
    public var accentRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.accentRGB) }
    public var onAccentRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.onAccentRGB) }
    public var textRGB: QuickThemeRGB { QuickThemeRGB(rgb: palette.textRGB) }
}

public struct QuickThemePalette: Equatable, Sendable {
    public let light: QuickThemeColorSet
    public let dark: QuickThemeColorSet

    public func colorSet(for scheme: ColorScheme) -> QuickThemeColorSet {
        scheme == .dark ? dark : light
    }
}

public struct QuickThemeTokens: Equatable, Sendable {
    public let presetID: QuickThemePresetID
    public let colorScheme: ColorScheme
    public let isDark: Bool
    public let palette: QuickDesignTokens.Palette

    public let canvas: Color
    public let surface: Color
    public let cardFill: Color
    public let elevatedSurface: Color
    public let sidebarSurface: Color
    public let titlebarSurface: Color
    public let controlSurface: Color
    public let accent: Color
    public let accentHover: Color
    public let onAccent: Color
    public let text: Color
    public let secondaryText: Color
    public let tertiaryText: Color
    public let divider: Color
    public let borderHairline: Color
    public let borderControl: Color

    public let selectionBg: Color
    public let selectionFg: Color
    public let selectionIndicator: Color

    public let ambientPrimary: Color
    public let ambientSecondary: Color
    public let ambientOpacityPrimary: Double
    public let ambientOpacitySecondary: Double

    public let glassBg: Color
    public let glassElevatedBg: Color
    public let glassCapsuleBg: Color
    public let glassBorder: Color
    public let glassBorderHighContrast: Color
    public let glassHighlight: Color
    public let glassShadow: Color

    public let toastBg: Color
    public let toastSolidBg: Color
    public let toastBorder: Color
    public let toastHighlight: Color
    public let toastText: Color

    public let statusInfoFg: Color
    public let statusInfoBg: Color
    public let statusInfoBorder: Color
    public let statusSuccessFg: Color
    public let statusSuccessBg: Color
    public let statusSuccessBorder: Color
    public let statusWarningFg: Color
    public let statusWarningBg: Color
    public let statusWarningBorder: Color
    public let statusDangerFg: Color
    public let statusDangerBg: Color
    public let statusDangerBorder: Color
    public let statusNeutralFg: Color
    public let statusNeutralBg: Color

    public let accentSoftBg: Color
    public let subtleControlBg: Color
    public let subtleControlPressedBg: Color

    public static let defaultLight = QuickThemeTokens.make(presetID: .classic, colorScheme: .light)

    public static func make(presetID: QuickThemePresetID, colorScheme: ColorScheme) -> QuickThemeTokens {
        let isDark = colorScheme == .dark
        let palette = QuickDesignTokens.palette(for: presetID.tokenPresetID, isDark: isDark)

        let capsuleSpec = QuickDesignTokens.Glass.capsule
        let sidebarSpec = QuickDesignTokens.Glass.sidebar
        let popoverSpec = QuickDesignTokens.Glass.popover

        let borderColor = palette.borderBaseRGB.color(
            opacity: sidebarSpec.borderOpacity(isDark: isDark, highContrast: false, reducedTransparency: false)
        )
        let highContrastBorder = palette.borderBaseRGB.color(
            opacity: sidebarSpec.highContrastBorderOpacity
        )

        return QuickThemeTokens(
            presetID: presetID,
            colorScheme: colorScheme,
            isDark: isDark,
            palette: palette,
            canvas: palette.canvas,
            surface: palette.surface,
            cardFill: palette.elevated,
            elevatedSurface: palette.elevated,
            sidebarSurface: palette.sidebar,
            titlebarSurface: palette.titlebar,
            controlSurface: palette.control,
            accent: palette.accent,
            accentHover: palette.accentHover,
            onAccent: palette.onAccent,
            text: palette.text,
            secondaryText: palette.textSecondary,
            tertiaryText: palette.muted,
            divider: palette.divider,
            borderHairline: palette.borderHairline,
            borderControl: palette.borderControl,
            selectionBg: palette.selectionBg,
            selectionFg: palette.selectionFg,
            selectionIndicator: palette.selectionIndicator,
            ambientPrimary: palette.ambientPrimary,
            ambientSecondary: palette.ambientSecondary,
            ambientOpacityPrimary: palette.ambientOpacityPrimary,
            ambientOpacitySecondary: palette.ambientOpacitySecondary,
            glassBg: palette.tintColor(for: sidebarSpec.tintRole, opacity: sidebarSpec.tintOpacity(isDark: isDark)),
            glassElevatedBg: palette.tintColor(for: popoverSpec.tintRole, opacity: popoverSpec.tintOpacity(isDark: isDark)),
            glassCapsuleBg: palette.tintColor(for: capsuleSpec.tintRole, opacity: capsuleSpec.tintOpacity(isDark: isDark)),
            glassBorder: borderColor,
            glassBorderHighContrast: highContrastBorder,
            glassHighlight: Color.white.opacity(sidebarSpec.topHighlightOpacity(isDark: isDark)),
            glassShadow: Color.black.opacity(sidebarSpec.shadowOpacity(isDark: isDark)),
            toastBg: palette.islandBg,
            toastSolidBg: palette.islandSolidBg,
            toastBorder: palette.islandBorder,
            toastHighlight: palette.islandHighlight,
            toastText: palette.islandText,
            statusInfoFg: palette.semantic.info.fg,
            statusInfoBg: palette.semantic.info.bg,
            statusInfoBorder: palette.semantic.info.border,
            statusSuccessFg: palette.semantic.success.fg,
            statusSuccessBg: palette.semantic.success.bg,
            statusSuccessBorder: palette.semantic.success.border,
            statusWarningFg: palette.semantic.warning.fg,
            statusWarningBg: palette.semantic.warning.bg,
            statusWarningBorder: palette.semantic.warning.border,
            statusDangerFg: palette.semantic.danger.fg,
            statusDangerBg: palette.semantic.danger.bg,
            statusDangerBorder: palette.semantic.danger.border,
            statusNeutralFg: palette.textSecondary,
            statusNeutralBg: palette.subtleFill,
            accentSoftBg: palette.selectionBg,
            subtleControlBg: palette.subtleFill,
            subtleControlPressedBg: palette.hoverFill
        )
    }

    public func glassSpec(for tier: QuickDesignTokens.GlassTier) -> QuickDesignTokens.GlassTierSpec {
        QuickDesignTokens.Glass.spec(for: tier)
    }
}

@MainActor
@Observable
public final class QuickSuiteThemeStore {
    public static let modeDefaultsKey = "quickextensions.theme.mode"
    public static let presetDefaultsKey = "quickextensions.theme.preset"

    public var mode: QuickThemeMode {
        didSet {
            defaults.set(mode.rawValue, forKey: Self.modeDefaultsKey)
            if oldValue != mode {
                themeTransitionNonce &+= 1
            }
        }
    }

    public var presetID: QuickThemePresetID {
        didSet {
            defaults.set(presetID.rawValue, forKey: Self.presetDefaultsKey)
            if oldValue != presetID {
                themeTransitionNonce &+= 1
            }
        }
    }

    /// Incremented on theme mode or palette changes to drive the subtle circular reveal transition.
    public var themeTransitionNonce: Int = 0
    public var themeTransitionOrigin: UnitPoint = .topTrailing

    @ObservationIgnored
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let rawMode = defaults.string(forKey: Self.modeDefaultsKey),
           let parsedMode = QuickThemeMode(rawValue: rawMode) {
            self.mode = parsedMode
        } else {
            self.mode = .system
        }

        if let rawPreset = defaults.string(forKey: Self.presetDefaultsKey),
           let parsedPreset = QuickThemePresetID(rawValue: rawPreset) {
            self.presetID = parsedPreset
        } else {
            self.presetID = .classic
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch mode {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }

    public var nsAppearance: NSAppearance? {
        switch mode {
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        case .system: return nil
        }
    }

    public func resolvedColorScheme(systemColorScheme: ColorScheme) -> ColorScheme {
        switch mode {
        case .light: return .light
        case .dark: return .dark
        case .system: return systemColorScheme
        }
    }

    public func tokens(systemColorScheme: ColorScheme) -> QuickThemeTokens {
        QuickThemeTokens.make(
            presetID: presetID,
            colorScheme: resolvedColorScheme(systemColorScheme: systemColorScheme)
        )
    }

    @discardableResult
    public func toggleDayNight(systemColorScheme: ColorScheme, origin: UnitPoint = .topTrailing) -> QuickThemeMode {
        themeTransitionOrigin = origin
        let effective = resolvedColorScheme(systemColorScheme: systemColorScheme)
        let next: QuickThemeMode = (effective == .dark) ? .light : .dark
        mode = next
        return next
    }

    public func selectMode(_ nextMode: QuickThemeMode, origin: UnitPoint = .center) {
        guard mode != nextMode else { return }
        themeTransitionOrigin = origin
        mode = nextMode
    }

    public func selectPreset(_ nextPreset: QuickThemePresetID, origin: UnitPoint = .center) {
        guard presetID != nextPreset else { return }
        themeTransitionOrigin = origin
        presetID = nextPreset
    }

    public func resetToSystem(origin: UnitPoint = .topTrailing) {
        themeTransitionOrigin = origin
        mode = .system
    }
}

private struct QuickSuiteTokensKey: EnvironmentKey {
    static let defaultValue: QuickThemeTokens = .defaultLight
}

extension EnvironmentValues {
    var quickSuiteTokens: QuickThemeTokens {
        get { self[QuickSuiteTokensKey.self] }
        set { self[QuickSuiteTokensKey.self] = newValue }
    }
}

struct QuickSuiteThemedRoot<Content: View>: View {
    let themeStore: QuickSuiteThemeStore
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var waveScale: CGFloat = 0.01
    @State private var waveOpacity: Double = 0
    @State private var waveTask: Task<Void, Never>?
    @ViewBuilder let content: () -> Content

    var body: some View {
        let effectiveScheme = themeStore.resolvedColorScheme(systemColorScheme: systemColorScheme)
        let tokens = QuickThemeTokens.make(presetID: themeStore.presetID, colorScheme: effectiveScheme)

        content()
            .overlay {
                if !reduceMotion && !reduceTransparency && waveOpacity > 0.001 {
                    GeometryReader { proxy in
                        let maxDim = max(proxy.size.width, proxy.size.height) * 2.4
                        let anchorX = proxy.size.width * themeStore.themeTransitionOrigin.x
                        let anchorY = proxy.size.height * themeStore.themeTransitionOrigin.y
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        tokens.accent.opacity(tokens.isDark ? 0.16 : 0.12),
                                        tokens.canvas.opacity(tokens.isDark ? 0.14 : 0.10),
                                        .clear
                                    ],
                                    center: .center,
                                    startRadius: 2,
                                    endRadius: max(120, maxDim * 0.5)
                                )
                            )
                            .frame(width: maxDim, height: maxDim)
                            .scaleEffect(waveScale)
                            .position(x: anchorX, y: anchorY)
                            .opacity(waveOpacity)
                    }
                    .allowsHitTesting(false)
                    .clipped()
                }
            }
            .environment(themeStore)
            .environment(\.quickSuiteTokens, tokens)
            .tint(tokens.accent)
            .foregroundStyle(tokens.text)
            .preferredColorScheme(themeStore.preferredColorScheme)
            .animation(reduceMotion ? nil : QuickDesignTokens.Springs.gentle.animation, value: effectiveScheme)
            .animation(reduceMotion ? nil : QuickDesignTokens.Springs.gentle.animation, value: themeStore.presetID)
            .onChange(of: themeStore.themeTransitionNonce) { _, _ in
                triggerCircularWave()
            }
    }

    private func triggerCircularWave() {
        guard !reduceMotion, !reduceTransparency else { return }
        waveTask?.cancel()
        waveScale = 0.06
        waveOpacity = 0.92
        withAnimation(QuickDesignTokens.Springs.gentle.animation) {
            waveScale = 1.05
        }
        withAnimation(.easeOut(duration: 0.42)) {
            waveOpacity = 0
        }
        waveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            if !Task.isCancelled {
                waveScale = 0.01
                waveOpacity = 0
            }
        }
    }
}
