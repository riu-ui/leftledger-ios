import SwiftUI

/// Launch splash (owner-approved 17 Dec 2026, matching logo v3): two matte
/// black cards with orange edges slide in tilted, the orange chip glows, an
/// orange light sweep crosses, then the name rises. ~1.1s, once per launch.
/// Drawn with SwiftUI shapes only — no image asset dependency.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cardsIn = false
    @State private var sweep = false
    @State private var textIn = false

    var body: some View {
        ZStack {
            LedgerTheme.background.ignoresSafeArea()
            VStack(spacing: 36) {
                cardStack
                nameBlock
            }
        }
        .onAppear { animate() }
    }

    private var cardStack: some View {
        ZStack {
            SplashCard(chip: false)
                .rotationEffect(.degrees(-14))
                .offset(x: cardsIn ? 34 : 190, y: cardsIn ? -34 : -70)
                .opacity(cardsIn ? 1 : 0)
            SplashCard(chip: true)
                .rotationEffect(.degrees(-14))
                .offset(x: cardsIn ? -34 : -190, y: cardsIn ? 34 : 70)
                .opacity(cardsIn ? 1 : 0)
            sweepBar
        }
        .frame(width: 300, height: 230)
    }

    private var sweepBar: some View {
        Capsule()
            .fill(LinearGradient(colors: [.clear, LedgerTheme.orange.opacity(0.85), .clear],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(width: 210, height: 3)
            .rotationEffect(.degrees(-14))
            .offset(x: sweep ? 190 : -190, y: -6)
            .opacity(sweep ? 0 : 0.9)
            .blur(radius: 1)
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
        .offset(y: textIn ? 0 : 14)
    }

    private func animate() {
        if reduceMotion {
            cardsIn = true
            textIn = true
            return
        }
        withAnimation(.spring(response: 0.62, dampingFraction: 0.78)) { cardsIn = true }
        withAnimation(.easeOut(duration: 0.55).delay(0.38)) { sweep = true }
        withAnimation(.easeOut(duration: 0.45).delay(0.55)) { textIn = true }
    }
}

private struct SplashCard: View {
    let chip: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(LedgerTheme.cardGradient)
            .frame(width: 196, height: 124)
            .overlay(borderLine)
            .overlay(alignment: .bottomLeading) { chipMark }
            .shadow(color: LedgerTheme.orange.opacity(0.28), radius: 18, y: 8)
    }

    private var borderLine: some View {
        RoundedRectangle(cornerRadius: 16)
            .stroke(LinearGradient(colors: [LedgerTheme.taupe.opacity(0.65), LedgerTheme.orange],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1.4)
    }

    @ViewBuilder
    private var chipMark: some View {
        if chip {
            RoundedRectangle(cornerRadius: 5)
                .fill(LedgerTheme.orangeGradient)
                .frame(width: 30, height: 22)
                .padding(16)
                .shadow(color: LedgerTheme.orange.opacity(0.8), radius: 7)
        }
    }
}
