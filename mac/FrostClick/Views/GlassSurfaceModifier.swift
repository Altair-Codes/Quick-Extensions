import SwiftUI

enum FrostPillTone {
    case ice
    case green
    case orange
    case neutral
    case red

    var foreground: Color {
        switch self {
        case .ice: return Color(red: 0.01, green: 0.45, blue: 0.78)
        case .green: return Color(red: 0.06, green: 0.52, blue: 0.34)
        case .orange: return Color(red: 0.76, green: 0.41, blue: 0.04)
        case .neutral: return Color.secondary
        case .red: return Color(red: 0.80, green: 0.16, blue: 0.22)
        }
    }

    var background: Color {
        switch self {
        case .ice: return Color(red: 0.85, green: 0.94, blue: 1.00)
        case .green: return Color(red: 0.84, green: 0.96, blue: 0.90)
        case .orange: return Color(red: 1.00, green: 0.93, blue: 0.82)
        case .neutral: return Color.secondary.opacity(0.12)
        case .red: return Color(red: 1.00, green: 0.87, blue: 0.88)
        }
    }
}

struct StatusPill: View {
    let text: String
    var tone: FrostPillTone = .ice
    var useLiquidGlass: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let label = Text(text)
            .font(.caption.weight(.medium))
            .foregroundStyle(colorScheme == .dark && tone != .neutral ? Color.white.opacity(0.92) : tone.foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)

        if useLiquidGlass, !reduceTransparency {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                label
                    .background(tone.background.opacity(colorScheme == .dark ? 0.25 : 0.85), in: Capsule())
                    .glassEffect(.regular, in: Capsule())
            } else {
                label.background(tone.background.opacity(colorScheme == .dark ? 0.25 : 1.0), in: Capsule())
            }
            #else
            label.background(tone.background.opacity(colorScheme == .dark ? 0.25 : 1.0), in: Capsule())
            #endif
        } else {
            label.background(tone.background.opacity(colorScheme == .dark ? 0.26 : 1.0), in: Capsule())
        }
    }
}

/// Crisp, lightweight Apple-native Bento card without expensive per-card offscreen blur compositing.
struct FrostGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let cardFill: Color = colorScheme == .dark
            ? Color(nsColor: .controlBackgroundColor).opacity(0.75)
            : Color.white
        let borderOpacity: Double = contrast == .increased ? 0.35 : 0.08

        content
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(cardFill, in: shape)
            .overlay(
                shape.strokeBorder(Color.primary.opacity(borderOpacity), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.04), radius: 8, y: 2)
    }
}

struct FrostPrimaryPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Color.accentColor.opacity(configuration.isPressed ? 0.82 : 1.0),
                in: Capsule()
            )
    }
}

struct FrostSecondaryPillButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .background(
                (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
                    .opacity(configuration.isPressed ? 0.6 : 1.0),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            )
    }
}

extension View {
    func frostGlassCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(FrostGlassCardModifier(cornerRadius: cornerRadius))
    }
}
