import SwiftUI

/// Soft, slowly drifting colour field that gives the glass surfaces something to refract.
struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        ZStack {
            (scheme == .dark
                ? Color(red: 0.04, green: 0.05, blue: 0.10)
                : Color(red: 0.94, green: 0.96, blue: 1.0))
            blob(.mailoraBlue, size: 340, x: drift ? -80 : -140, y: drift ? -250 : -190)
            blob(.mailoraViolet, size: 300, x: drift ? 150 : 90, y: drift ? 40 : 110)
            blob(.mailoraTeal, size: 280, x: drift ? -110 : -50, y: drift ? 330 : 260)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }

    private func blob(_ color: Color, size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        Circle()
            .fill(color.opacity(scheme == .dark ? 0.5 : 0.4))
            .frame(width: size, height: size)
            .blur(radius: 70)
            .offset(x: x, y: y)
    }
}

extension View {
    func auroraBackground() -> some View {
        background { AuroraBackground().ignoresSafeArea() }
    }
}
