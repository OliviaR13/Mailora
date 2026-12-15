import SwiftUI

// MARK: - Liquid Glass
//
// On iOS 26+ (built with Xcode 26 / Swift 6.2+) this uses the native `glassEffect`.
// On older systems or older toolchains it falls back to a material blur with a
// specular edge highlight, so the app still builds with Xcode 16 and runs on iOS 17.

#if compiler(>=6.2)
@available(iOS 26.0, *)
private func nativeGlass(tint: Color?, interactive: Bool) -> Glass {
    var glass = Glass.regular
    if let tint { glass = glass.tint(tint) }
    if interactive { glass = glass.interactive() }
    return glass
}
#endif

extension View {
    /// Applies a Liquid Glass surface clipped to `shape`.
    @ViewBuilder
    func liquidGlass<S: InsettableShape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(nativeGlass(tint: tint, interactive: interactive), in: shape)
        } else {
            self.fallbackGlass(in: shape, tint: tint)
        }
        #else
        self.fallbackGlass(in: shape, tint: tint)
        #endif
    }

    fileprivate func fallbackGlass<S: InsettableShape>(in shape: S, tint: Color?) -> some View {
        self
            .background(.ultraThinMaterial, in: shape)
            .background(shape.fill((tint ?? .clear).opacity(tint == nil ? 0 : 0.6)))
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.65), .white.opacity(0.08), .white.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
            )
            .shadow(color: .black.opacity(0.12), radius: 14, x: 0, y: 8)
    }
}

/// Groups nearby glass elements so they blend and morph together on iOS 26.
struct LiquidGlassContainer<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// Capsule glass button. Set `prominent` for the primary call to action.
struct GlassButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.vertical, 15)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .liquidGlass(in: Capsule(), tint: tint, interactive: true)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Floating circular glass action button.
struct GlassFloatingButton: View {
    let systemName: String
    let accessibilityLabel: String
    var tint: Color = .mailoraBlue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .liquidGlass(in: Circle(), tint: tint, interactive: true)
        .accessibilityLabel(accessibilityLabel)
    }
}
