// =============================================================================
// AUTO-GENERATED FILE — DO NOT EDIT DIRECTLY
// Source: design-tokens/design-tokens.json
// Generator: python3 scripts/generate_design_tokens.py
// =============================================================================

import Foundation
import SwiftUI

/// Single-source Quick Suite Design Tokens (v2.0).
/// Pure Foundation + SwiftUI constants — safe for host apps and unit tests.
public enum QuickDesignTokens {
    public static let version: String = "2.1.0"
    public static let defaultPresetID: PresetID = .classic

    // MARK: - Preset ID

    public enum PresetID: String, CaseIterable, Identifiable, Codable, Sendable {
        case classic
        case paperBasalt = "paper-basalt"
        case mossPine = "moss-pine"
        case glacierTide = "glacier-tide"

        public var id: String { rawValue }

        public var displayName: String {
            switch self {
            case .classic: return "经典极简"
            case .paperBasalt: return "暖纸玄武"
            case .mossPine: return "青苔松夜"
            case .glacierTide: return "冰岩深潮"
            }
        }

        public var englishName: String {
            switch self {
            case .classic: return "Classic Minimal"
            case .paperBasalt: return "Paper & Basalt"
            case .mossPine: return "Moss & Pine"
            case .glacierTide: return "Glacier & Tide"
            }
        }

        public var subtitle: String {
            switch self {
            case .classic: return "克制白日柔灰纸面与两档分层炭灰夜晚，配 Quick 家族专属青蓝"
            case .paperBasalt: return "护眼暖白桦木纸面与温润玄武深夜，适合长文阅读与沉浸写作"
            case .mossPine: return "季风青苔笔记绿与松林静谧深夜，适合日常记录与代码开发"
            case .glacierTide: return "清透冰岩浅蓝与深海暗潮蓝调，冷静克制的专注工具台"
            }
        }

        public func palette(isDark: Bool) -> Palette {
            QuickDesignTokens.palette(for: self, isDark: isDark)
        }

        public func palette(for colorScheme: ColorScheme) -> Palette {
            QuickDesignTokens.palette(for: self, isDark: colorScheme == .dark)
        }
    }

    // MARK: - RGB Color Utility

    public struct RGB: Equatable, Hashable, Sendable {
        public let hex: String
        public let hexValue: UInt32
        public let red: Double
        public let green: Double
        public let blue: Double

        public init(hex: String, hexValue: UInt32) {
            self.hex = hex
            self.hexValue = hexValue
            self.red = Double((hexValue >> 16) & 0xFF) / 255.0
            self.green = Double((hexValue >> 8) & 0xFF) / 255.0
            self.blue = Double(hexValue & 0xFF) / 255.0
        }

        public var relativeLuminance: Double {
            func linearize(_ c: Double) -> Double {
                c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
        }

        public func contrastRatio(with other: RGB) -> Double {
            let hi = max(relativeLuminance, other.relativeLuminance)
            let lo = min(relativeLuminance, other.relativeLuminance)
            return (hi + 0.05) / (lo + 0.05)
        }

        public func color(opacity: Double = 1.0) -> Color {
            Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
        }
    }

    // MARK: - Semantic Color Tokens

    public struct SemanticColor: Equatable, Hashable, Sendable {
        public let fgRGB: RGB
        public let bgOpacity: Double
        public let borderOpacity: Double

        public var fgHex: String { fgRGB.hex }
        public var fgHexValue: UInt32 { fgRGB.hexValue }
        public var fg: Color { fgRGB.color() }
        public var bg: Color { fgRGB.color(opacity: bgOpacity) }
        public var border: Color { fgRGB.color(opacity: borderOpacity) }

        public init(fgRGB: RGB, bgOpacity: Double, borderOpacity: Double) {
            self.fgRGB = fgRGB
            self.bgOpacity = bgOpacity
            self.borderOpacity = borderOpacity
        }
    }

    public struct SemanticColors: Equatable, Hashable, Sendable {
        public let success: SemanticColor
        public let warning: SemanticColor
        public let danger: SemanticColor
        public let info: SemanticColor

        public init(success: SemanticColor, warning: SemanticColor, danger: SemanticColor, info: SemanticColor) {
            self.success = success
            self.warning = warning
            self.danger = danger
            self.info = info
        }
    }

    // MARK: - Resolved Palette

    public struct Palette: Equatable, Hashable, Sendable {
        public let presetID: PresetID
        public let isDark: Bool
        public let canvasRGB: RGB
        public let surfaceRGB: RGB
        public let elevatedRGB: RGB
        public let sidebarRGB: RGB
        public let titlebarRGB: RGB
        public let statusbarRGB: RGB
        public let controlRGB: RGB
        public let accentRGB: RGB
        public let accentHoverRGB: RGB
        public let onAccentRGB: RGB
        public let textRGB: RGB
        public let textSecondaryRGB: RGB
        public let mutedRGB: RGB
        public let borderBaseRGB: RGB
        public let ambientPrimaryRGB: RGB
        public let ambientSecondaryRGB: RGB
        public let ambientOpacityPrimary: Double
        public let ambientOpacitySecondary: Double
        public let islandBgRGB: RGB
        public let islandBgOpacity: Double
        public let islandTextRGB: RGB
        public let semantic: SemanticColors

        public var canvasHex: String { canvasRGB.hex }
        public var surfaceHex: String { surfaceRGB.hex }
        public var elevatedHex: String { elevatedRGB.hex }
        public var sidebarHex: String { sidebarRGB.hex }
        public var titlebarHex: String { titlebarRGB.hex }
        public var accentHex: String { accentRGB.hex }
        public var accentHoverHex: String { accentHoverRGB.hex }
        public var onAccentHex: String { onAccentRGB.hex }
        public var textHex: String { textRGB.hex }
        public var textSecondaryHex: String { textSecondaryRGB.hex }
        public var mutedHex: String { mutedRGB.hex }

        public var canvasHexValue: UInt32 { canvasRGB.hexValue }
        public var surfaceHexValue: UInt32 { surfaceRGB.hexValue }
        public var elevatedHexValue: UInt32 { elevatedRGB.hexValue }
        public var sidebarHexValue: UInt32 { sidebarRGB.hexValue }
        public var accentHexValue: UInt32 { accentRGB.hexValue }
        public var textHexValue: UInt32 { textRGB.hexValue }

        public var canvas: Color { canvasRGB.color() }
        public var surface: Color { surfaceRGB.color() }
        public var elevated: Color { elevatedRGB.color() }
        public var sidebar: Color { sidebarRGB.color() }
        public var titlebar: Color { titlebarRGB.color() }
        public var statusbar: Color { statusbarRGB.color() }
        public var control: Color { controlRGB.color() }
        public var accent: Color { accentRGB.color() }
        public var accentHover: Color { accentHoverRGB.color() }
        public var onAccent: Color { onAccentRGB.color() }
        public var text: Color { textRGB.color() }
        public var textSecondary: Color { textSecondaryRGB.color() }
        public var muted: Color { mutedRGB.color() }
        public var ambientPrimary: Color { ambientPrimaryRGB.color() }
        public var ambientSecondary: Color { ambientSecondaryRGB.color() }

        public var selectionBg: Color { accentRGB.color(opacity: Selection.backgroundOpacity) }
        public var selectionFg: Color { accentRGB.color() }
        public var selectionIndicator: Color { accentRGB.color() }
        public var borderHairline: Color { borderBaseRGB.color(opacity: isDark ? 0.085 : 0.08) }
        public var borderControl: Color { borderBaseRGB.color(opacity: isDark ? 0.155 : 0.145) }
        public var divider: Color { borderBaseRGB.color(opacity: isDark ? 0.10 : 0.085) }
        public var subtleFill: Color { borderBaseRGB.color(opacity: isDark ? 0.065 : 0.042) }
        public var hoverFill: Color { borderBaseRGB.color(opacity: isDark ? 0.10 : 0.065) }

        public var islandBg: Color { islandBgRGB.color(opacity: islandBgOpacity) }
        public var islandSolidBg: Color { islandBgRGB.color() }
        public var islandBorder: Color { Color.white.opacity(0.16) }
        public var islandHighlight: Color { Color.white.opacity(isDark ? 0.24 : 0.22) }
        public var islandText: Color { islandTextRGB.color() }

        public func tintColor(for role: SurfaceRole, opacity: Double = 1.0) -> Color {
            switch role {
            case .canvas: return canvasRGB.color(opacity: opacity)
            case .surface: return surfaceRGB.color(opacity: opacity)
            case .elevated: return elevatedRGB.color(opacity: opacity)
            case .sidebar: return sidebarRGB.color(opacity: opacity)
            }
        }
    }

    public enum SurfaceRole: String, Sendable {
        case canvas
        case surface
        case elevated
        case sidebar
    }

    // MARK: - Three-Tier Liquid Glass Specification

    public enum GlassTier: String, CaseIterable, Identifiable, Sendable {
        case capsule
        case sidebar
        case popover

        public var id: String { rawValue }

        public var spec: GlassTierSpec {
            Glass.spec(for: self)
        }
    }

    public enum GlassMaterialKind: String, Sendable {
        case ultraThinMaterial
        case thinMaterial
        case regularMaterial
        case thickMaterial

        public var material: Material {
            switch self {
            case .ultraThinMaterial: return .ultraThinMaterial
            case .thinMaterial: return .thinMaterial
            case .regularMaterial: return .regularMaterial
            case .thickMaterial: return .thickMaterial
            }
        }
    }

    public struct GlassTierSpec: Equatable, Hashable, Sendable {
        public let tier: GlassTier
        public let cssBlurPx: CGFloat
        public let innerBorderWidth: CGFloat
        public let materialLight: GlassMaterialKind
        public let materialDark: GlassMaterialKind
        public let tintRole: SurfaceRole
        public let tintOpacityLight: Double
        public let tintOpacityDark: Double
        public let borderOpacityLight: Double
        public let borderOpacityDark: Double
        public let highContrastBorderOpacity: Double
        public let topHighlightOpacityLight: Double
        public let topHighlightOpacityDark: Double
        public let rimHighlightOpacityLight: Double
        public let rimHighlightOpacityDark: Double
        public let shadowRadius: CGFloat
        public let shadowY: CGFloat
        public let shadowOpacityLight: Double
        public let shadowOpacityDark: Double
        public let macOS26GlassEffect: String
        public let macOS26Interactive: Bool
        public let reducedTransparencyLightRole: SurfaceRole
        public let reducedTransparencyDarkRole: SurfaceRole
        public let reducedTransparencyBorderOpacityLight: Double
        public let reducedTransparencyBorderOpacityDark: Double

        public func material(isDark: Bool) -> Material {
            (isDark ? materialDark : materialLight).material
        }

        public func tintOpacity(isDark: Bool) -> Double {
            isDark ? tintOpacityDark : tintOpacityLight
        }

        public func borderOpacity(isDark: Bool, highContrast: Bool = false, reducedTransparency: Bool = false) -> Double {
            if highContrast { return highContrastBorderOpacity }
            if reducedTransparency {
                return isDark ? reducedTransparencyBorderOpacityDark : reducedTransparencyBorderOpacityLight
            }
            return isDark ? borderOpacityDark : borderOpacityLight
        }

        public func topHighlightOpacity(isDark: Bool, reducedTransparency: Bool = false) -> Double {
            if reducedTransparency { return 0 }
            return isDark ? topHighlightOpacityDark : topHighlightOpacityLight
        }

        public func rimHighlightOpacity(isDark: Bool, reducedTransparency: Bool = false) -> Double {
            if reducedTransparency { return 0 }
            return isDark ? rimHighlightOpacityDark : rimHighlightOpacityLight
        }

        public func shadowOpacity(isDark: Bool) -> Double {
            isDark ? shadowOpacityDark : shadowOpacityLight
        }

        public func reducedTransparencyFill(palette: Palette) -> Color {
            palette.tintColor(for: palette.isDark ? reducedTransparencyDarkRole : reducedTransparencyLightRole)
        }
    }

    public enum Glass {
        public static let capsule = GlassTierSpec(
            tier: .capsule,
            cssBlurPx: 18,
            innerBorderWidth: 1,
            materialLight: .ultraThinMaterial,
            materialDark: .ultraThinMaterial,
            tintRole: .elevated,
            tintOpacityLight: 0.42,
            tintOpacityDark: 0.44,
            borderOpacityLight: 0.13,
            borderOpacityDark: 0.156,
            highContrastBorderOpacity: 0.35,
            topHighlightOpacityLight: 1,
            topHighlightOpacityDark: 0.28,
            rimHighlightOpacityLight: 0.56,
            rimHighlightOpacityDark: 0.17,
            shadowRadius: 8,
            shadowY: 3,
            shadowOpacityLight: 0.07,
            shadowOpacityDark: 0.28,
            macOS26GlassEffect: "regular.interactive",
            macOS26Interactive: true,
            reducedTransparencyLightRole: .elevated,
            reducedTransparencyDarkRole: .elevated,
            reducedTransparencyBorderOpacityLight: 0.18,
            reducedTransparencyBorderOpacityDark: 0.2
        )

        public static let sidebar = GlassTierSpec(
            tier: .sidebar,
            cssBlurPx: 26,
            innerBorderWidth: 1,
            materialLight: .thinMaterial,
            materialDark: .thinMaterial,
            tintRole: .sidebar,
            tintOpacityLight: 0.56,
            tintOpacityDark: 0.58,
            borderOpacityLight: 0.137,
            borderOpacityDark: 0.15,
            highContrastBorderOpacity: 0.35,
            topHighlightOpacityLight: 1,
            topHighlightOpacityDark: 0.24,
            rimHighlightOpacityLight: 0.52,
            rimHighlightOpacityDark: 0.15,
            shadowRadius: 12,
            shadowY: 5,
            shadowOpacityLight: 0.08,
            shadowOpacityDark: 0.32,
            macOS26GlassEffect: "regular",
            macOS26Interactive: false,
            reducedTransparencyLightRole: .sidebar,
            reducedTransparencyDarkRole: .sidebar,
            reducedTransparencyBorderOpacityLight: 0.16,
            reducedTransparencyBorderOpacityDark: 0.18
        )

        public static let popover = GlassTierSpec(
            tier: .popover,
            cssBlurPx: 34,
            innerBorderWidth: 1,
            materialLight: .regularMaterial,
            materialDark: .regularMaterial,
            tintRole: .elevated,
            tintOpacityLight: 0.76,
            tintOpacityDark: 0.78,
            borderOpacityLight: 0.12,
            borderOpacityDark: 0.14,
            highContrastBorderOpacity: 0.35,
            topHighlightOpacityLight: 0.9,
            topHighlightOpacityDark: 0.22,
            rimHighlightOpacityLight: 0.42,
            rimHighlightOpacityDark: 0.12,
            shadowRadius: 18,
            shadowY: 8,
            shadowOpacityLight: 0.12,
            shadowOpacityDark: 0.44,
            macOS26GlassEffect: "regular",
            macOS26Interactive: false,
            reducedTransparencyLightRole: .elevated,
            reducedTransparencyDarkRole: .elevated,
            reducedTransparencyBorderOpacityLight: 0.2,
            reducedTransparencyBorderOpacityDark: 0.24
        )

        public static func spec(for tier: GlassTier) -> GlassTierSpec {
            switch tier {
            case .capsule: return capsule
            case .sidebar: return sidebar
            case .popover: return popover
            }
        }
    }

    // MARK: - Typography Three Tiers

    public enum Typography {
        public static let caption: CGFloat = 11
        public static let body: CGFloat = 13
        public static let title: CGFloat = 15
        public static let pageTitle: CGFloat = 20
        public static let mono: CGFloat = 12

        public static let captionLineHeight: CGFloat = 1.35
        public static let bodyLineHeight: CGFloat = 1.5
        public static let titleLineHeight: CGFloat = 1.35
        public static let pageTitleLineHeight: CGFloat = 1.2

        public static var captionFont: Font { .system(size: caption, weight: .medium) }
        public static var bodyFont: Font { .system(size: body, weight: .regular) }
        public static var bodyMediumFont: Font { .system(size: body, weight: .medium) }
        public static var titleFont: Font { .system(size: title, weight: .semibold) }
        public static var pageTitleFont: Font { .system(size: pageTitle, weight: .semibold) }
        public static var monoFont: Font { .system(size: mono, weight: .regular, design: .monospaced) }
    }

    // MARK: - Concentric Radii Ladder

    public enum Radii {
        public static let shell: CGFloat = 14
        public static let panel: CGFloat = 12
        public static let item: CGFloat = 8
        public static let sm: CGFloat = 6
        public static let pill: CGFloat = 999
    }

    // MARK: - Window & Control Geometry

    public enum Geometry {
        public static let titlebarHeight: CGFloat = 48
        public static let trafficLightCenterY: CGFloat = 24
        public static let trafficLightSafeLeading: CGFloat = 74
        public static let capsuleHeight: CGFloat = 32
        public static let capsuleButtonSize: CGFloat = 28
        public static let sidebarInset: CGFloat = 8
        public static let formLabelWidth: CGFloat = 96
        public static let formControlHeight: CGFloat = 32
    }

    // MARK: - Three-Tier Physics Springs

    public struct SpringPreset: Equatable, Hashable, Sendable {
        public let duration: Double
        public let bounce: Double
        public let stiffness: Double
        public let damping: Double

        public var animation: Animation {
            .spring(duration: duration, bounce: bounce)
        }

        public func animation(reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : animation
        }
    }

    public enum Springs {
        public static let snappy = SpringPreset(
            duration: 0.22,
            bounce: 0.1,
            stiffness: 815.67,
            damping: 51.41
        )
        public static let gentle = SpringPreset(
            duration: 0.35,
            bounce: 0.14,
            stiffness: 322.27,
            damping: 30.88
        )
        public static let bouncy = SpringPreset(
            duration: 0.42,
            bounce: 0.22,
            stiffness: 223.8,
            damping: 23.34
        )
    }

    public enum Motion {
        public static let openDuration: Double = 0.18
        public static let closeDuration: Double = 0.125
        public static let pressScale: CGFloat = 0.96
        public static let errorShakeOffset: CGFloat = 4
        public static let errorShakeCount: Int = 2
    }

    // MARK: - Selection & Badge Contracts

    public enum Selection {
        public static let backgroundOpacity: Double = 0.12
        public static let accentText: Bool = true
        public static let indicatorWidth: CGFloat = 3
        public static let indicatorCornerRadius: CGFloat = 2
        public static let indicatorVerticalInset: CGFloat = 6
        public static let fullRowSolidFillForbidden: Bool = true
    }

    public enum Badge {
        public static let exceptionsOnly: Bool = true
        public static let forbiddenForNormalState: Bool = true
        public static let forbiddenForCounts: Bool = true
    }

    // MARK: - Palette Lookup

    public static func palette(rawPresetID: String, isDark: Bool) -> Palette {
        let preset = PresetID(rawValue: rawPresetID) ?? defaultPresetID
        return palette(for: preset, isDark: isDark)
    }

    public static func palette(for presetID: PresetID, isDark: Bool) -> Palette {
        switch (presetID, isDark) {
        case (.classic, false):
            return Palette(
                presetID: .classic,
                isDark: false,
                canvasRGB: RGB(hex: "#F5F5F7", hexValue: 0xF5F5F7),
                surfaceRGB: RGB(hex: "#EAECEF", hexValue: 0xEAECEF),
                elevatedRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                sidebarRGB: RGB(hex: "#ECEEF2", hexValue: 0xECEEF2),
                titlebarRGB: RGB(hex: "#F1F3F6", hexValue: 0xF1F3F6),
                statusbarRGB: RGB(hex: "#F0F2F5", hexValue: 0xF0F2F5),
                controlRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                accentRGB: RGB(hex: "#066698", hexValue: 0x066698),
                accentHoverRGB: RGB(hex: "#05537C", hexValue: 0x05537C),
                onAccentRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                textRGB: RGB(hex: "#1D1D1F", hexValue: 0x1D1D1F),
                textSecondaryRGB: RGB(hex: "#525864", hexValue: 0x525864),
                mutedRGB: RGB(hex: "#616875", hexValue: 0x616875),
                borderBaseRGB: RGB(hex: "#0F172A", hexValue: 0x0F172A),
                ambientPrimaryRGB: RGB(hex: "#066698", hexValue: 0x066698),
                ambientSecondaryRGB: RGB(hex: "#2F8FA3", hexValue: 0x2F8FA3),
                ambientOpacityPrimary: 0.11,
                ambientOpacitySecondary: 0.08,
                islandBgRGB: RGB(hex: "#171A21", hexValue: 0x171A21),
                islandBgOpacity: 0.9,
                islandTextRGB: RGB(hex: "#F5F7FA", hexValue: 0xF5F7FA),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#15663E", hexValue: 0x15663E), bgOpacity: 0.12, borderOpacity: 0.24),
                    warning: SemanticColor(fgRGB: RGB(hex: "#8A4F04", hexValue: 0x8A4F04), bgOpacity: 0.12, borderOpacity: 0.24),
                    danger: SemanticColor(fgRGB: RGB(hex: "#B82531", hexValue: 0xB82531), bgOpacity: 0.12, borderOpacity: 0.24),
                    info: SemanticColor(fgRGB: RGB(hex: "#066698", hexValue: 0x066698), bgOpacity: 0.12, borderOpacity: 0.24)
                )
            )
        case (.classic, true):
            return Palette(
                presetID: .classic,
                isDark: true,
                canvasRGB: RGB(hex: "#121418", hexValue: 0x121418),
                surfaceRGB: RGB(hex: "#1C1F26", hexValue: 0x1C1F26),
                elevatedRGB: RGB(hex: "#252932", hexValue: 0x252932),
                sidebarRGB: RGB(hex: "#1D2129", hexValue: 0x1D2129),
                titlebarRGB: RGB(hex: "#1A1E26", hexValue: 0x1A1E26),
                statusbarRGB: RGB(hex: "#161920", hexValue: 0x161920),
                controlRGB: RGB(hex: "#252932", hexValue: 0x252932),
                accentRGB: RGB(hex: "#4DC4F0", hexValue: 0x4DC4F0),
                accentHoverRGB: RGB(hex: "#6DD0F5", hexValue: 0x6DD0F5),
                onAccentRGB: RGB(hex: "#07141D", hexValue: 0x07141D),
                textRGB: RGB(hex: "#E8ECF2", hexValue: 0xE8ECF2),
                textSecondaryRGB: RGB(hex: "#A1A9B8", hexValue: 0xA1A9B8),
                mutedRGB: RGB(hex: "#8790A1", hexValue: 0x8790A1),
                borderBaseRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                ambientPrimaryRGB: RGB(hex: "#4DC4F0", hexValue: 0x4DC4F0),
                ambientSecondaryRGB: RGB(hex: "#2B7A9E", hexValue: 0x2B7A9E),
                ambientOpacityPrimary: 0.13,
                ambientOpacitySecondary: 0.1,
                islandBgRGB: RGB(hex: "#1A1E26", hexValue: 0x1A1E26),
                islandBgOpacity: 0.92,
                islandTextRGB: RGB(hex: "#F2F5FA", hexValue: 0xF2F5FA),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#58D69B", hexValue: 0x58D69B), bgOpacity: 0.14, borderOpacity: 0.28),
                    warning: SemanticColor(fgRGB: RGB(hex: "#F3B958", hexValue: 0xF3B958), bgOpacity: 0.14, borderOpacity: 0.28),
                    danger: SemanticColor(fgRGB: RGB(hex: "#FC8B94", hexValue: 0xFC8B94), bgOpacity: 0.14, borderOpacity: 0.28),
                    info: SemanticColor(fgRGB: RGB(hex: "#4DC4F0", hexValue: 0x4DC4F0), bgOpacity: 0.14, borderOpacity: 0.28)
                )
            )
        case (.paperBasalt, false):
            return Palette(
                presetID: .paperBasalt,
                isDark: false,
                canvasRGB: RGB(hex: "#FAF8F2", hexValue: 0xFAF8F2),
                surfaceRGB: RGB(hex: "#EFEADC", hexValue: 0xEFEADC),
                elevatedRGB: RGB(hex: "#FFFDF8", hexValue: 0xFFFDF8),
                sidebarRGB: RGB(hex: "#F3EFE4", hexValue: 0xF3EFE4),
                titlebarRGB: RGB(hex: "#F6F2E8", hexValue: 0xF6F2E8),
                statusbarRGB: RGB(hex: "#F4EFE4", hexValue: 0xF4EFE4),
                controlRGB: RGB(hex: "#FFFDF8", hexValue: 0xFFFDF8),
                accentRGB: RGB(hex: "#7A5D0F", hexValue: 0x7A5D0F),
                accentHoverRGB: RGB(hex: "#634B0B", hexValue: 0x634B0B),
                onAccentRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                textRGB: RGB(hex: "#23211B", hexValue: 0x23211B),
                textSecondaryRGB: RGB(hex: "#575245", hexValue: 0x575245),
                mutedRGB: RGB(hex: "#6B6455", hexValue: 0x6B6455),
                borderBaseRGB: RGB(hex: "#23211B", hexValue: 0x23211B),
                ambientPrimaryRGB: RGB(hex: "#8E6B18", hexValue: 0x8E6B18),
                ambientSecondaryRGB: RGB(hex: "#B07B4B", hexValue: 0xB07B4B),
                ambientOpacityPrimary: 0.11,
                ambientOpacitySecondary: 0.08,
                islandBgRGB: RGB(hex: "#1D1B17", hexValue: 0x1D1B17),
                islandBgOpacity: 0.9,
                islandTextRGB: RGB(hex: "#FBF8F1", hexValue: 0xFBF8F1),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#386332", hexValue: 0x386332), bgOpacity: 0.12, borderOpacity: 0.24),
                    warning: SemanticColor(fgRGB: RGB(hex: "#8E4B11", hexValue: 0x8E4B11), bgOpacity: 0.12, borderOpacity: 0.24),
                    danger: SemanticColor(fgRGB: RGB(hex: "#A63229", hexValue: 0xA63229), bgOpacity: 0.12, borderOpacity: 0.24),
                    info: SemanticColor(fgRGB: RGB(hex: "#285F73", hexValue: 0x285F73), bgOpacity: 0.12, borderOpacity: 0.24)
                )
            )
        case (.paperBasalt, true):
            return Palette(
                presetID: .paperBasalt,
                isDark: true,
                canvasRGB: RGB(hex: "#121417", hexValue: 0x121417),
                surfaceRGB: RGB(hex: "#1B1F24", hexValue: 0x1B1F24),
                elevatedRGB: RGB(hex: "#242930", hexValue: 0x242930),
                sidebarRGB: RGB(hex: "#171A1F", hexValue: 0x171A1F),
                titlebarRGB: RGB(hex: "#16191E", hexValue: 0x16191E),
                statusbarRGB: RGB(hex: "#15181C", hexValue: 0x15181C),
                controlRGB: RGB(hex: "#242930", hexValue: 0x242930),
                accentRGB: RGB(hex: "#F0915A", hexValue: 0xF0915A),
                accentHoverRGB: RGB(hex: "#F5A576", hexValue: 0xF5A576),
                onAccentRGB: RGB(hex: "#1A120D", hexValue: 0x1A120D),
                textRGB: RGB(hex: "#E8EAED", hexValue: 0xE8EAED),
                textSecondaryRGB: RGB(hex: "#A5AAB2", hexValue: 0xA5AAB2),
                mutedRGB: RGB(hex: "#8A909A", hexValue: 0x8A909A),
                borderBaseRGB: RGB(hex: "#E8EAED", hexValue: 0xE8EAED),
                ambientPrimaryRGB: RGB(hex: "#F0915A", hexValue: 0xF0915A),
                ambientSecondaryRGB: RGB(hex: "#9E6A4E", hexValue: 0x9E6A4E),
                ambientOpacityPrimary: 0.13,
                ambientOpacitySecondary: 0.09,
                islandBgRGB: RGB(hex: "#1C1F24", hexValue: 0x1C1F24),
                islandBgOpacity: 0.92,
                islandTextRGB: RGB(hex: "#F5F2EC", hexValue: 0xF5F2EC),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#82CE8E", hexValue: 0x82CE8E), bgOpacity: 0.14, borderOpacity: 0.28),
                    warning: SemanticColor(fgRGB: RGB(hex: "#EEBC6F", hexValue: 0xEEBC6F), bgOpacity: 0.14, borderOpacity: 0.28),
                    danger: SemanticColor(fgRGB: RGB(hex: "#F5948B", hexValue: 0xF5948B), bgOpacity: 0.14, borderOpacity: 0.28),
                    info: SemanticColor(fgRGB: RGB(hex: "#80C0DC", hexValue: 0x80C0DC), bgOpacity: 0.14, borderOpacity: 0.28)
                )
            )
        case (.mossPine, false):
            return Palette(
                presetID: .mossPine,
                isDark: false,
                canvasRGB: RGB(hex: "#F3F6EE", hexValue: 0xF3F6EE),
                surfaceRGB: RGB(hex: "#E4EBDA", hexValue: 0xE4EBDA),
                elevatedRGB: RGB(hex: "#FAFDF7", hexValue: 0xFAFDF7),
                sidebarRGB: RGB(hex: "#EAF0E2", hexValue: 0xEAF0E2),
                titlebarRGB: RGB(hex: "#EDF2E6", hexValue: 0xEDF2E6),
                statusbarRGB: RGB(hex: "#EBF0E3", hexValue: 0xEBF0E3),
                controlRGB: RGB(hex: "#FAFDF7", hexValue: 0xFAFDF7),
                accentRGB: RGB(hex: "#34672B", hexValue: 0x34672B),
                accentHoverRGB: RGB(hex: "#285221", hexValue: 0x285221),
                onAccentRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                textRGB: RGB(hex: "#1C2B1A", hexValue: 0x1C2B1A),
                textSecondaryRGB: RGB(hex: "#485C45", hexValue: 0x485C45),
                mutedRGB: RGB(hex: "#5A6E57", hexValue: 0x5A6E57),
                borderBaseRGB: RGB(hex: "#1C2B1A", hexValue: 0x1C2B1A),
                ambientPrimaryRGB: RGB(hex: "#34672B", hexValue: 0x34672B),
                ambientSecondaryRGB: RGB(hex: "#3E7A66", hexValue: 0x3E7A66),
                ambientOpacityPrimary: 0.11,
                ambientOpacitySecondary: 0.08,
                islandBgRGB: RGB(hex: "#152118", hexValue: 0x152118),
                islandBgOpacity: 0.9,
                islandTextRGB: RGB(hex: "#F2F8F3", hexValue: 0xF2F8F3),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#266134", hexValue: 0x266134), bgOpacity: 0.12, borderOpacity: 0.24),
                    warning: SemanticColor(fgRGB: RGB(hex: "#83510C", hexValue: 0x83510C), bgOpacity: 0.12, borderOpacity: 0.24),
                    danger: SemanticColor(fgRGB: RGB(hex: "#A82E38", hexValue: 0xA82E38), bgOpacity: 0.12, borderOpacity: 0.24),
                    info: SemanticColor(fgRGB: RGB(hex: "#1E606B", hexValue: 0x1E606B), bgOpacity: 0.12, borderOpacity: 0.24)
                )
            )
        case (.mossPine, true):
            return Palette(
                presetID: .mossPine,
                isDark: true,
                canvasRGB: RGB(hex: "#0C1411", hexValue: 0x0C1411),
                surfaceRGB: RGB(hex: "#15221D", hexValue: 0x15221D),
                elevatedRGB: RGB(hex: "#1F302A", hexValue: 0x1F302A),
                sidebarRGB: RGB(hex: "#111C18", hexValue: 0x111C18),
                titlebarRGB: RGB(hex: "#101A16", hexValue: 0x101A16),
                statusbarRGB: RGB(hex: "#0F1915", hexValue: 0x0F1915),
                controlRGB: RGB(hex: "#1F302A", hexValue: 0x1F302A),
                accentRGB: RGB(hex: "#5FC79A", hexValue: 0x5FC79A),
                accentHoverRGB: RGB(hex: "#77D4AC", hexValue: 0x77D4AC),
                onAccentRGB: RGB(hex: "#081711", hexValue: 0x081711),
                textRGB: RGB(hex: "#E3EEE8", hexValue: 0xE3EEE8),
                textSecondaryRGB: RGB(hex: "#9BB3A7", hexValue: 0x9BB3A7),
                mutedRGB: RGB(hex: "#809A8D", hexValue: 0x809A8D),
                borderBaseRGB: RGB(hex: "#E3EEE8", hexValue: 0xE3EEE8),
                ambientPrimaryRGB: RGB(hex: "#5FC79A", hexValue: 0x5FC79A),
                ambientSecondaryRGB: RGB(hex: "#2D7A6E", hexValue: 0x2D7A6E),
                ambientOpacityPrimary: 0.13,
                ambientOpacitySecondary: 0.1,
                islandBgRGB: RGB(hex: "#15221D", hexValue: 0x15221D),
                islandBgOpacity: 0.92,
                islandTextRGB: RGB(hex: "#EDF7F2", hexValue: 0xEDF7F2),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#65CCA0", hexValue: 0x65CCA0), bgOpacity: 0.14, borderOpacity: 0.28),
                    warning: SemanticColor(fgRGB: RGB(hex: "#EEBE66", hexValue: 0xEEBE66), bgOpacity: 0.14, borderOpacity: 0.28),
                    danger: SemanticColor(fgRGB: RGB(hex: "#F78E96", hexValue: 0xF78E96), bgOpacity: 0.14, borderOpacity: 0.28),
                    info: SemanticColor(fgRGB: RGB(hex: "#70C9D5", hexValue: 0x70C9D5), bgOpacity: 0.14, borderOpacity: 0.28)
                )
            )
        case (.glacierTide, false):
            return Palette(
                presetID: .glacierTide,
                isDark: false,
                canvasRGB: RGB(hex: "#F2F6F9", hexValue: 0xF2F6F9),
                surfaceRGB: RGB(hex: "#E1EAF0", hexValue: 0xE1EAF0),
                elevatedRGB: RGB(hex: "#FAFDFF", hexValue: 0xFAFDFF),
                sidebarRGB: RGB(hex: "#E8F0F5", hexValue: 0xE8F0F5),
                titlebarRGB: RGB(hex: "#ECF3F7", hexValue: 0xECF3F7),
                statusbarRGB: RGB(hex: "#E9F1F6", hexValue: 0xE9F1F6),
                controlRGB: RGB(hex: "#FAFDFF", hexValue: 0xFAFDFF),
                accentRGB: RGB(hex: "#1A6580", hexValue: 0x1A6580),
                accentHoverRGB: RGB(hex: "#135066", hexValue: 0x135066),
                onAccentRGB: RGB(hex: "#FFFFFF", hexValue: 0xFFFFFF),
                textRGB: RGB(hex: "#142A36", hexValue: 0x142A36),
                textSecondaryRGB: RGB(hex: "#435D6C", hexValue: 0x435D6C),
                mutedRGB: RGB(hex: "#506978", hexValue: 0x506978),
                borderBaseRGB: RGB(hex: "#142A36", hexValue: 0x142A36),
                ambientPrimaryRGB: RGB(hex: "#1A6580", hexValue: 0x1A6580),
                ambientSecondaryRGB: RGB(hex: "#367F88", hexValue: 0x367F88),
                ambientOpacityPrimary: 0.11,
                ambientOpacitySecondary: 0.08,
                islandBgRGB: RGB(hex: "#11202B", hexValue: 0x11202B),
                islandBgOpacity: 0.9,
                islandTextRGB: RGB(hex: "#F0F7FC", hexValue: 0xF0F7FC),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#186650", hexValue: 0x186650), bgOpacity: 0.12, borderOpacity: 0.24),
                    warning: SemanticColor(fgRGB: RGB(hex: "#894F09", hexValue: 0x894F09), bgOpacity: 0.12, borderOpacity: 0.24),
                    danger: SemanticColor(fgRGB: RGB(hex: "#B0283D", hexValue: 0xB0283D), bgOpacity: 0.12, borderOpacity: 0.24),
                    info: SemanticColor(fgRGB: RGB(hex: "#1A6580", hexValue: 0x1A6580), bgOpacity: 0.12, borderOpacity: 0.24)
                )
            )
        case (.glacierTide, true):
            return Palette(
                presetID: .glacierTide,
                isDark: true,
                canvasRGB: RGB(hex: "#0A141E", hexValue: 0x0A141E),
                surfaceRGB: RGB(hex: "#132232", hexValue: 0x132232),
                elevatedRGB: RGB(hex: "#1D3146", hexValue: 0x1D3146),
                sidebarRGB: RGB(hex: "#0F1C2A", hexValue: 0x0F1C2A),
                titlebarRGB: RGB(hex: "#0E1A27", hexValue: 0x0E1A27),
                statusbarRGB: RGB(hex: "#0D1824", hexValue: 0x0D1824),
                controlRGB: RGB(hex: "#1D3146", hexValue: 0x1D3146),
                accentRGB: RGB(hex: "#5BC0E3", hexValue: 0x5BC0E3),
                accentHoverRGB: RGB(hex: "#78CEEB", hexValue: 0x78CEEB),
                onAccentRGB: RGB(hex: "#07141E", hexValue: 0x07141E),
                textRGB: RGB(hex: "#E2EDF4", hexValue: 0xE2EDF4),
                textSecondaryRGB: RGB(hex: "#98B2C5", hexValue: 0x98B2C5),
                mutedRGB: RGB(hex: "#7E9AB0", hexValue: 0x7E9AB0),
                borderBaseRGB: RGB(hex: "#E2EDF4", hexValue: 0xE2EDF4),
                ambientPrimaryRGB: RGB(hex: "#5BC0E3", hexValue: 0x5BC0E3),
                ambientSecondaryRGB: RGB(hex: "#2A6B8F", hexValue: 0x2A6B8F),
                ambientOpacityPrimary: 0.13,
                ambientOpacitySecondary: 0.1,
                islandBgRGB: RGB(hex: "#122130", hexValue: 0x122130),
                islandBgOpacity: 0.92,
                islandTextRGB: RGB(hex: "#EDF5FB", hexValue: 0xEDF5FB),
                semantic: SemanticColors(
                    success: SemanticColor(fgRGB: RGB(hex: "#5FD2AF", hexValue: 0x5FD2AF), bgOpacity: 0.14, borderOpacity: 0.28),
                    warning: SemanticColor(fgRGB: RGB(hex: "#F2C268", hexValue: 0xF2C268), bgOpacity: 0.14, borderOpacity: 0.28),
                    danger: SemanticColor(fgRGB: RGB(hex: "#FA909E", hexValue: 0xFA909E), bgOpacity: 0.14, borderOpacity: 0.28),
                    info: SemanticColor(fgRGB: RGB(hex: "#5BC0E3", hexValue: 0x5BC0E3), bgOpacity: 0.14, borderOpacity: 0.28)
                )
            )
        }
    }
}
