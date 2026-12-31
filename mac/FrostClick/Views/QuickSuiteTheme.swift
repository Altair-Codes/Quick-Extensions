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

    public var title: String {
        switch self {
        case .classic: return "经典极简"
        case .paperBasalt: return "暖纸玄武"
        case .mossPine: return "青苔松夜"
        case .glacierTide: return "冰岩深潮"
        }
    }

    public var subtitle: String {
        switch self {
        case .classic: return "苹果纸感与深邃炭灰"
        case .paperBasalt: return "护眼长文写作阅读"
        case .mossPine: return "笔记与代码开发"
        case .glacierTide: return "冷静克制工具台"
        }
    }

    public var palette: QuickThemePalette {
        switch self {
        case .classic:
            return QuickThemePalette(
                light: QuickThemeColorSet(
                    canvasHex: "#FFFFFF",
                    surfaceHex: "#F3F4F6",
                    accentHex: "#007AFF",
                    textHex: "#1D1D1F"
                ),
                dark: QuickThemeColorSet(
                    canvasHex: "#181A1E",
                    surfaceHex: "#22252C",
                    accentHex: "#4DA3FF",
                    textHex: "#E7EAF0"
                )
            )
        case .paperBasalt:
            return QuickThemePalette(
                light: QuickThemeColorSet(
                    canvasHex: "#FAF8F2",
                    surfaceHex: "#EFEADC",
                    accentHex: "#7A5D0F",
                    textHex: "#23211B"
                ),
                dark: QuickThemeColorSet(
                    canvasHex: "#15171A",
                    surfaceHex: "#1F2328",
                    accentHex: "#F0915A",
                    textHex: "#E8EAED"
                )
            )
        case .mossPine:
            return QuickThemePalette(
                light: QuickThemeColorSet(
                    canvasHex: "#F3F6EE",
                    surfaceHex: "#E4EBDA",
                    accentHex: "#386C2E",
                    textHex: "#1C2B1A"
                ),
                dark: QuickThemeColorSet(
                    canvasHex: "#0E1714",
                    surfaceHex: "#172420",
                    accentHex: "#5FC79A",
                    textHex: "#E3EEE8"
                )
            )
        case .glacierTide:
            return QuickThemePalette(
                light: QuickThemeColorSet(
                    canvasHex: "#F2F6F9",
                    surfaceHex: "#E1EAF0",
                    accentHex: "#1F6F8B",
                    textHex: "#142A36"
                ),
                dark: QuickThemeColorSet(
                    canvasHex: "#0B1622",
                    surfaceHex: "#132434",
                    accentHex: "#4FB3D9",
                    textHex: "#E2EDF4"
                )
            )
        }
    }
}

public struct QuickThemeRGB: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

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
    public let canvasHex: String
    public let surfaceHex: String
    public let accentHex: String
    public let textHex: String

    public var canvasRGB: QuickThemeRGB { QuickThemeRGB(hex: canvasHex) }
    public var surfaceRGB: QuickThemeRGB { QuickThemeRGB(hex: surfaceHex) }
    public var accentRGB: QuickThemeRGB { QuickThemeRGB(hex: accentHex) }
    public var textRGB: QuickThemeRGB { QuickThemeRGB(hex: textHex) }

    public var onAccentRGB: QuickThemeRGB {
        let white = QuickThemeRGB(red: 1, green: 1, blue: 1)
        let deepInk = QuickThemeRGB(hex: "#0D1318")
        return accentRGB.contrastRatio(with: white) >= accentRGB.contrastRatio(with: deepInk)
            ? white
            : deepInk
    }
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

    public let canvas: Color
    public let surface: Color
    public let cardFill: Color
    public let elevatedSurface: Color
    public let accent: Color
    public let onAccent: Color
    public let text: Color
    public let secondaryText: Color
    public let tertiaryText: Color
    public let divider: Color

    public let glassBg: Color
    public let glassElevatedBg: Color
    public let glassCapsuleBg: Color
    public let glassBorder: Color
    public let glassBorderHighContrast: Color
    public let glassHighlight: Color
    public let glassSheenColors: [Color]
    public let glassShadow: Color

    public let toastBg: Color
    public let toastBorder: Color
    public let toastHighlight: Color
    public let toastText: Color

    public let statusInfoFg: Color
    public let statusInfoBg: Color
    public let statusSuccessFg: Color
    public let statusSuccessBg: Color
    public let statusWarningFg: Color
    public let statusWarningBg: Color
    public let statusDangerFg: Color
    public let statusDangerBg: Color
    public let statusNeutralFg: Color
    public let statusNeutralBg: Color

    public let accentSoftBg: Color
    public let subtleControlBg: Color
    public let subtleControlPressedBg: Color

    public static let defaultLight = QuickThemeTokens.make(presetID: .classic, colorScheme: .light)

    public static func make(presetID: QuickThemePresetID, colorScheme: ColorScheme) -> QuickThemeTokens {
        let isDark = colorScheme == .dark
        let set = presetID.palette.colorSet(for: colorScheme)
        let canvasRGB = set.canvasRGB
        let surfaceRGB = set.surfaceRGB
        let accentRGB = set.accentRGB
        let textRGB = set.textRGB
        let white = QuickThemeRGB(red: 1, green: 1, blue: 1)
        let black = QuickThemeRGB(red: 0, green: 0, blue: 0)

        let cardFillRGB: QuickThemeRGB = isDark
            ? surfaceRGB.mixed(with: canvasRGB, fraction: 0.28)
            : canvasRGB.mixed(with: white, fraction: 0.55)
        let elevatedRGB: QuickThemeRGB = isDark
            ? surfaceRGB.mixed(with: white, fraction: 0.04)
            : canvasRGB.mixed(with: white, fraction: 0.78)
        let glassBaseRGB: QuickThemeRGB = isDark
            ? surfaceRGB.mixed(with: QuickThemeRGB(hex: "#1E2128"), fraction: 0.45)
            : white.mixed(with: surfaceRGB, fraction: 0.22)
        let capsuleBaseRGB: QuickThemeRGB = isDark
            ? surfaceRGB.mixed(with: QuickThemeRGB(hex: "#242730"), fraction: 0.45)
            : white.mixed(with: surfaceRGB, fraction: 0.16)

        let borderBase = isDark ? white : QuickThemeRGB(hex: "#0F172A")
        let successBase = isDark ? QuickThemeRGB(hex: "#58D197") : QuickThemeRGB(hex: "#0F7A50")
        let warningBase = isDark ? QuickThemeRGB(hex: "#F4B459") : QuickThemeRGB(hex: "#A85B05")
        let dangerBase = isDark ? QuickThemeRGB(hex: "#FF7B83") : QuickThemeRGB(hex: "#BE2431")

        let toastRGB = isDark ? QuickThemeRGB(hex: "#12141A") : QuickThemeRGB(hex: "#17191F")
        let toastFg = QuickThemeRGB(hex: "#F5F7FA")

        return QuickThemeTokens(
            presetID: presetID,
            colorScheme: colorScheme,
            isDark: isDark,
            canvas: canvasRGB.color(),
            surface: surfaceRGB.color(),
            cardFill: cardFillRGB.color(opacity: isDark ? 0.88 : 0.90),
            elevatedSurface: elevatedRGB.color(),
            accent: accentRGB.color(),
            onAccent: set.onAccentRGB.color(),
            text: textRGB.color(),
            secondaryText: textRGB.color(opacity: isDark ? 0.72 : 0.65),
            tertiaryText: textRGB.color(opacity: isDark ? 0.50 : 0.44),
            divider: borderBase.color(opacity: isDark ? 0.12 : 0.10),
            glassBg: glassBaseRGB.color(opacity: isDark ? 0.72 : 0.68),
            glassElevatedBg: elevatedRGB.color(opacity: isDark ? 0.86 : 0.84),
            glassCapsuleBg: capsuleBaseRGB.color(opacity: isDark ? 0.74 : 0.72),
            glassBorder: borderBase.color(opacity: isDark ? 0.11 : 0.105),
            glassBorderHighContrast: borderBase.color(opacity: 0.35),
            glassHighlight: white.color(opacity: isDark ? 0.14 : 0.88),
            glassSheenColors: isDark
                ? [white.color(opacity: 0.08), white.color(opacity: 0.02), .clear]
                : [white.color(opacity: 0.54), white.color(opacity: 0.10), QuickThemeRGB(hex: "#0F172A").color(opacity: 0.025)],
            glassShadow: black.color(opacity: isDark ? 0.32 : 0.08),
            toastBg: toastRGB.color(opacity: isDark ? 0.90 : 0.88),
            toastBorder: white.color(opacity: isDark ? 0.14 : 0.16),
            toastHighlight: white.color(opacity: 0.24),
            toastText: toastFg.color(),
            statusInfoFg: accentRGB.color(),
            statusInfoBg: accentRGB.color(opacity: isDark ? 0.18 : 0.12),
            statusSuccessFg: successBase.color(),
            statusSuccessBg: successBase.color(opacity: isDark ? 0.18 : 0.12),
            statusWarningFg: warningBase.color(),
            statusWarningBg: warningBase.color(opacity: isDark ? 0.18 : 0.13),
            statusDangerFg: dangerBase.color(),
            statusDangerBg: dangerBase.color(opacity: isDark ? 0.20 : 0.12),
            statusNeutralFg: textRGB.color(opacity: isDark ? 0.74 : 0.66),
            statusNeutralBg: textRGB.color(opacity: isDark ? 0.12 : 0.075),
            accentSoftBg: accentRGB.color(opacity: isDark ? 0.16 : 0.10),
            subtleControlBg: borderBase.color(opacity: isDark ? 0.08 : 0.045),
            subtleControlPressedBg: borderBase.color(opacity: isDark ? 0.14 : 0.09)
        )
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
        }
    }

    public var presetID: QuickThemePresetID {
        didSet {
            defaults.set(presetID.rawValue, forKey: Self.presetDefaultsKey)
        }
    }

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
    public func toggleDayNight(systemColorScheme: ColorScheme) -> QuickThemeMode {
        let effective = resolvedColorScheme(systemColorScheme: systemColorScheme)
        let next: QuickThemeMode = (effective == .dark) ? .light : .dark
        mode = next
        return next
    }

    public func resetToSystem() {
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
    @ViewBuilder let content: () -> Content

    var body: some View {
        let effectiveScheme = themeStore.resolvedColorScheme(systemColorScheme: systemColorScheme)
        let tokens = QuickThemeTokens.make(presetID: themeStore.presetID, colorScheme: effectiveScheme)

        content()
            .environment(themeStore)
            .environment(\.quickSuiteTokens, tokens)
            .tint(tokens.accent)
            .foregroundStyle(tokens.text)
            .preferredColorScheme(themeStore.preferredColorScheme)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: effectiveScheme)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: themeStore.presetID)
    }
}
