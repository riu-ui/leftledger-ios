import SwiftUI

/// Launch splash: the owner's exact Leftledger logo image (two matte black
/// cards, glowing orange chip, orange light trail) fading/scaling in on the
/// app background, then the name rises. ~1s, once per launch.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoIn = false
    @State private var textIn = false

    var body: some View {
        ZStack {
            LedgerTheme.background.ignoresSafeArea()
            VStack(spacing: 28) {
                logoImage
                nameBlock
            }
            .padding(.horizontal, 32)
        }
        .onAppear { animate() }
    }

    private var logoImage: some View {
        Image("LogoSplash")
            .resizable()
            .scaledToFit()
            .frame(width: 264, height: 264)
            .clipShape(RoundedRectangle(cornerRadius: 56, style: .continuous))
            .shadow(color: LedgerTheme.orange.opacity(0.22), radius: 28, y: 12)
            .opacity(logoIn ? 1 : 0)
            .scaleEffect(logoIn ? 1 : 0.94)
    }

    private var nameBlock: some View {
        VStack(spacing: 6) {
            Text("Leftledger")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(LedgerTheme.textPrimary)
            Text("Left to spend, every day")
                .font(.subheadline)
                .foregroundStyle(LedgerTheme.taupe)
        }
        .opacity(textIn ? 1 : 0)
        .offset(y: textIn ? 0 : 12)
    }

    private func animate() {
        if reduceMotion {
            logoIn = true
            textIn = true
            return
        }
        withAnimation(.easeOut(duration: 0.55)) { logoIn = true }
        withAnimation(.easeOut(duration: 0.45).delay(0.4)) { textIn = true }
    }
}
