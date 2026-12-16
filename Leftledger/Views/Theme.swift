import SwiftUI

// Leftledger design system — HITAM ORANYE theme (owner-approved 16 Dec 2026
// from his reference image): near-black #17181A surfaces, vivid orange
// #FF6A2B accent, warm taupe #B8A894 support, off-white #F2EFE9 text.
// Income is off-white, expenses are warm gray, both with +/− signs.
// The physical card visual is matte black with an orange chip.
// Variable names are kept (emerald = primary accent) so every existing
// view picks up the new look without edits; only the values changed.

enum LedgerTheme {
    // Hitam Oranye palette (owner-approved 16 Dec 2026, from his reference
    // image): near-black surfaces, vivid orange accent, warm taupe support.
    // Variable names are kept (emerald = primary accent) so every existing
    // view picks up the new look without edits; only the values changed.
    static let background = Color(red: 0.090, green: 0.094, blue: 0.102) // #17181A
    static let surface = Color(red: 0.118, green: 0.122, blue: 0.133) // #1E1F22
    static let surfaceElevated = Color(red: 0.149, green: 0.153, blue: 0.169) // #26272B
    static let headerDark = Color(red: 0.090, green: 0.094, blue: 0.102) // #17181A
    static let headerGradient = LinearGradient(
        colors: [Color(red: 0.090, green: 0.094, blue: 0.102), Color(red: 0.118, green: 0.122, blue: 0.133)],
        startPoint: .top, endPoint: .bottom)
    static let border = Color.white.opacity(0.09)
    /// Primary accent — vivid orange #FF6A2B.
    static let orange = Color(red: 1.0, green: 0.416, blue: 0.169) // #FF6A2B
    static let orangeSoft = Color(red: 1.0, green: 0.541, blue: 0.239) // #FF8A3D
    static let taupe = Color(red: 0.722, green: 0.659, blue: 0.580) // #B8A894
    static let emerald = orange
    static let emeraldSoft = orange.opacity(0.16)
    static let emeraldDeep = Color(red: 0.851, green: 0.325, blue: 0.110) // #D9531C
    static let orangeGradient = LinearGradient(
        colors: [orangeSoft, orange],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let blueGradient = orangeGradient
    /// Matte-black gradient of the physical card visual.
    static let cardGradient = LinearGradient(
        colors: [Color(red: 0.165, green: 0.165, blue: 0.176), Color(red: 0.063, green: 0.063, blue: 0.071), Color(red: 0.118, green: 0.122, blue: 0.133)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Per-card matte variations: orange / copper / graphite, chosen by index.
    static func cardGradientVariant(_ variant: Int) -> LinearGradient {
        switch ((variant % 3) + 3) % 3 {
        case 0:
            return LinearGradient(colors: [Color(red: 0.165, green: 0.165, blue: 0.176), Color(red: 0.063, green: 0.063, blue: 0.071), Color(red: 0.278, green: 0.141, blue: 0.078)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        case 1:
            return LinearGradient(colors: [Color(red: 0.329, green: 0.176, blue: 0.106), Color(red: 0.106, green: 0.071, blue: 0.055), Color(red: 0.165, green: 0.125, blue: 0.102)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        default:
            return LinearGradient(colors: [Color(red: 0.216, green: 0.216, blue: 0.227), Color(red: 0.090, green: 0.094, blue: 0.102), Color(red: 0.149, green: 0.141, blue: 0.133)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
    static let surfaceGradient = LinearGradient(
        colors: [Color(red: 0.133, green: 0.137, blue: 0.149), Color(red: 0.102, green: 0.106, blue: 0.114)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let silverGradient = orangeGradient
    /// Hero gradient: near-black warmed with a hint of orange.
    static let heroGradient = LinearGradient(
        colors: [Color(red: 0.165, green: 0.149, blue: 0.141), Color(red: 0.090, green: 0.094, blue: 0.102), Color(red: 0.216, green: 0.125, blue: 0.078)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let textPrimary = Color(red: 0.949, green: 0.937, blue: 0.914) // #F2EFE9
    static let textSecondary = Color(red: 0.655, green: 0.620, blue: 0.573) // #A79E92 warm gray
    static let textMuted = Color(red: 0.431, green: 0.404, blue: 0.369) // #6E675E
    static let danger = Color(red: 1.0, green: 0.416, blue: 0.169)
    static let warning = Color(red: 1.0, green: 0.541, blue: 0.239)
    static let income = Color(red: 0.949, green: 0.937, blue: 0.914)
    static let expense = Color(red: 0.655, green: 0.620, blue: 0.573)
    /// Text on the matte-black physical-card visual.
    static let cardTextPrimary = Color(red: 0.949, green: 0.937, blue: 0.914)
    static let cardTextSecondary = Color(red: 0.949, green: 0.937, blue: 0.914).opacity(0.68)

    static let cornerRadius: CGFloat = 24
    static let cardPadding: CGFloat = 16
}

extension View {
    func ledgerCard() -> some View {
        self
            .padding(LedgerTheme.cardPadding)
            .background(LedgerTheme.surfaceGradient)
            .clipShape(RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.40), radius: 14, x: 0, y: 6)
    }

    /// Dark-grey hero card for Total Balance (black-silver, off-white text).
    func ledgerHeroLightCard() -> some View {
        self
            .padding(LedgerTheme.cardPadding)
            .background(LedgerTheme.heroGradient)
            .clipShape(RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: LedgerTheme.orange.opacity(0.18), radius: 18, x: 0, y: 8)
    }

    /// Black physical card visual.
    func ledgerHeroCard() -> some View {
        self
            .padding(LedgerTheme.cardPadding)
            .background(LedgerTheme.cardGradient)
            .clipShape(RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.40), radius: 18, x: 0, y: 8)
    }

    func ledgerScreenBackground() -> some View {
        self.background(LedgerTheme.background.ignoresSafeArea())
    }

    /// Near-black header band for navigation bars (off-white title)
    /// over the black body. Apply inside a NavigationStack.
    func ledgerNavBar() -> some View {
        self
            .toolbarBackground(LedgerTheme.headerDark, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

extension Double {
    func asCurrency(_ code: String = "IDR") -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = code
        f.maximumFractionDigits = code == "IDR" ? 0 : 2
        return f.string(from: NSNumber(value: self)) ?? "\(code) \(self)"
    }
}

extension Date {
    var monthYearLabel: String {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f.string(from: self)
    }
    var shortDateLabel: String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: self)
    }
    func startOfMonth() -> Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? self
    }
}
