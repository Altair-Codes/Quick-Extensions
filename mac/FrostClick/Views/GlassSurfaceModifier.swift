import SwiftUI

/// Applies ice-blue liquid glass styling on macOS 26+ while falling back to native
/// materials on macOS 14–15 and opaque system surfaces when Reduce Transparency is active.
struct FrostGlassCardModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let borderOpacity = contrast == .increased ? 0.55 : 0.24

        if reduceTransparency {
            content
                .background(Color(nsColor: .controlBackgroundColor), in: shape)
                .overlay(
                    shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: contrast == .increased ? 1.5 : 1)
                )
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                content
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.61, green: 0.90, blue: 1.00).opacity(0.14),
                                Color(red: 0.22, green: 0.74, blue: 0.97).opacity(0.06)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: shape
                    )
                    .glassEffect(.regular, in: shape)
                    .overlay(
                        shape.strokeBorder(Color.cyan.opacity(borderOpacity), lineWidth: 1)
                    )
            } else {
                fallbackMaterial(content: content, shape: shape, borderOpacity: borderOpacity)
            }
            #else
            fallbackMaterial(content: content, shape: shape, borderOpacity: borderOpacity)
            #endif
        }
    }

    private func fallbackMaterial(content: Content, shape: RoundedRectangle, borderOpacity: Double) -> some View {
        content
            .background(.regularMaterial, in: shape)
            .overlay(
                shape.strokeBorder(Color.cyan.opacity(borderOpacity), lineWidth: 1)
            )
    }
}

extension View {
    func frostGlassCard(cornerRadius: CGFloat = 14) -> some View {
        modifier(FrostGlassCardModifier(cornerRadius: cornerRadius))
    }
}
