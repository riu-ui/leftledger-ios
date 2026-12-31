import SwiftUI

struct TransactionRowView: View {
    let tx: TransactionRecord

    private var initials: String {
        let words = tx.merchant.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first.map(String.init) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LedgerTheme.emeraldSoft).frame(width: 46, height: 46)
                Text(initials).font(.subheadline.bold()).foregroundStyle(LedgerTheme.orange)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(tx.merchant).font(.subheadline.bold()).foregroundStyle(LedgerTheme.textPrimary).lineLimit(1)
                HStack(spacing: 6) {
                    HStack(spacing: 3) {
                        Image(systemName: tx.category.systemImage).font(.caption)
                        Text(tx.category.displayName).font(.caption.bold())
                    }
                    .foregroundStyle(LedgerTheme.taupe)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Color.white.opacity(0.06)).clipShape(Capsule())
                    Text(tx.date.shortDateLabel).font(.caption).foregroundStyle(LedgerTheme.textMuted)
                    if tx.category == .uncategorized {
                        Text("Needs review").font(.caption.bold()).foregroundStyle(LedgerTheme.warning)
                    }
                }
                HStack(spacing: 4) {
                    Image(systemName: tx.source.systemImage).font(.caption)
                    Text(tx.source.rawValue).font(.caption)
                    Text("· \(tx.syncStatus.rawValue)").font(.caption)
                }
                .foregroundStyle(LedgerTheme.textMuted)
            }
            Spacer()
            Text((tx.kind == .income ? "+" : "−") + tx.amount.asCurrency(tx.currencyCode))
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(tx.kind == .income ? LedgerTheme.income : LedgerTheme.textSecondary)
        }
        .padding(.vertical, 4)
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.caption.bold())
            .tracking(1)
            .foregroundStyle(LedgerTheme.textSecondary)
    }
}

struct StatCard: View {
    let label: String
    let value: String
    let tint: Color
    var icon: String? = nil
    var detail: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon).font(.caption.bold()).foregroundStyle(LedgerTheme.emerald)
                }
                Text(label).font(.caption).foregroundStyle(LedgerTheme.textSecondary)
            }
            Text(value).font(.headline).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.72)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(LedgerTheme.textMuted).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ledgerCard()
    }
}

struct PaceRingView: View {
    let progress: Double
    let label: String
    var body: some View {
        ZStack {
            Circle().stroke(LedgerTheme.orange.opacity(0.14), lineWidth: 10)
            Circle()
                .trim(from: 0, to: max(0.02, min(progress, 1)))
                .stroke(LedgerTheme.silverGradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text("\(Int(min(max(progress, 0), 1) * 100))%")
                    .font(.headline.bold()).foregroundStyle(LedgerTheme.textPrimary)
                Text(label).font(.caption).foregroundStyle(LedgerTheme.textMuted)
            }
        }
        .frame(width: 92, height: 92)
    }
}

struct SpendingCalendarView: View {
    let transactions: [TransactionRecord]
    let month: Date

    private var calendar: Calendar { Calendar.current }
    private var daysInMonth: Int { calendar.range(of: .day, in: .month, for: month)?.count ?? 30 }
    private var firstWeekdayOffset: Int {
        let first = month.startOfMonth()
        return (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
    }
    private var spendByDay: [Int: Double] {
        var out: [Int: Double] = [:]
        for tx in transactions where tx.kind == .expense && calendar.isDate(tx.date, equalTo: month, toGranularity: .month) {
            out[calendar.component(.day, from: tx.date), default: 0] += tx.amount
        }
        return out
    }
    private var maxSpend: Double { spendByDay.values.max() ?? 0 }
    private var heaviestDay: (Int, Double)? { spendByDay.max { $0.value < $1.value } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeader(title: "Every day at a glance")
                Spacer()
                if let heaviestDay {
                    Text("Heaviest: \(heaviestDay.0) · \(heaviestDay.1.asCurrency())")
                        .font(.caption.bold()).foregroundStyle(LedgerTheme.textSecondary)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(0..<firstWeekdayOffset, id: \.self) { _ in Color.clear.frame(height: 34) }
                ForEach(1...daysInMonth, id: \.self) { day in
                    let spent = spendByDay[day] ?? 0
                    let intensity = maxSpend > 0 ? spent / maxSpend : 0
                    let isToday = calendar.isDateInToday(month.startOfMonth().addingTimeInterval(Double(day - 1) * 86400))
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(spent > 0 ? LedgerTheme.emerald.opacity(0.18 + intensity * 0.72) : Color.white.opacity(0.045))
                        Text("\(day)")
                            .font(.caption.bold())
                            .foregroundStyle(intensity > 0.55 ? Color.black : LedgerTheme.textSecondary)
                    }
                    .frame(height: 34)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(isToday ? LedgerTheme.orange : Color.white.opacity(0.05), lineWidth: isToday ? 1.5 : 1)
                    )
                    .accessibilityLabel("Day \(day), spent \(spent.asCurrency())")
                }
            }
            HStack(spacing: 6) {
                Text("Less").font(.caption).foregroundStyle(LedgerTheme.textMuted)
                ForEach([0.08, 0.30, 0.55, 0.85], id: \.self) { opacity in
                    RoundedRectangle(cornerRadius: 4).fill(LedgerTheme.emerald.opacity(opacity)).frame(width: 18, height: 10)
                }
                Text("More").font(.caption).foregroundStyle(LedgerTheme.textMuted)
                Spacer()
                Text(month.monthYearLabel).font(.caption).foregroundStyle(LedgerTheme.textMuted)
            }
        }
        .ledgerCard()
    }
}

// MARK: - Swipeable bank / crypto cards (reference image-156.png)
//
// One dark-navy card visual per account, in a horizontal paging carousel:
// swipe left / right to move between cards, dots + "1 / 3" show where you
// are. This is the "Cards & Accounts" screen from the reference, reused
// on Home (your cards under the balance) and in Integrations.
// The card itself is a visual only — it shows the institution, the last
// 4 digits from the account name when present, and this month's spend
// from real transactions. It never shows a full card number (Leftledger
// never stores one).

struct BankCardVisual: View {
    let account: AccountRecord
    let spentThisMonth: Double
    var variant: Int = 0
    @State private var flipped = false

    private var last4: String {
        if account.last4.count == 4 { return account.last4 }
        let digits = account.name.filter(\.isNumber)
        return digits.count >= 4 ? String(digits.suffix(4)) : "••••"
    }

    private var typeLabel: String {
        switch account.type {
        case "credit": "Credit"
        case "debit", "card": "Debit"
        default: account.type.capitalized
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Circle().fill(Color.white.opacity(0.07)).frame(width: 220, height: 220).offset(x: 210, y: -120)
            Circle().stroke(Color.white.opacity(0.10), lineWidth: 1).frame(width: 300, height: 300).offset(x: 190, y: -150)
            if flipped {
                cardBack
                    .scaleEffect(x: -1, y: 1)
            } else {
                cardFront
            }
        }
        .frame(maxWidth: .infinity, minHeight: 188, alignment: .leading)
        .padding(LedgerTheme.cardPadding)
        .background(LedgerTheme.cardGradientVariant(variant))
        .overlay(
            LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0.02), Color.clear],
                           startPoint: .topLeading, endPoint: .center)
        )
        .clipShape(RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous)
                .stroke(LinearGradient(colors: [Color.white.opacity(0.38), LedgerTheme.orange.opacity(0.30), Color.white.opacity(0.08)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
        .shadow(color: LedgerTheme.orange.opacity(0.20), radius: 18, x: 0, y: 8)
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .onTapGesture { withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) { flipped.toggle() } }
        .accessibilityHint("Tap to flip the card")
    }

    @ViewBuilder
    private var cardFront: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardFrontHeader
            cardFrontChipRow
            cardFrontAmounts
        }
    }

    @ViewBuilder
    private var cardFrontHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(account.institution.isEmpty ? account.name : account.institution)
                    .font(.headline.bold()).foregroundStyle(LedgerTheme.cardTextPrimary).lineLimit(1)
                Text(typeLabel)
                    .font(.caption.bold()).foregroundStyle(LedgerTheme.cardTextSecondary)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.white.opacity(0.10)).clipShape(Capsule())
            }
            Spacer()
            Image(systemName: "wave.3.right").font(.title3.bold()).foregroundStyle(LedgerTheme.cardTextSecondary)
        }
    }

    @ViewBuilder
    private var cardFrontChipRow: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 7)
                .fill(LedgerTheme.silverGradient)
                .frame(width: 46, height: 34)
                .overlay {
                    VStack(spacing: 0) {
                        Rectangle().fill(Color.black.opacity(0.35)).frame(height: 1)
                        Rectangle().fill(Color.black.opacity(0.35)).frame(width: 1, height: 34)
                    }
                }
            Text("••••  ••••  ••••  \(last4)")
                .font(.title3.bold().monospaced()).foregroundStyle(LedgerTheme.cardTextPrimary)
        }
    }

    private var isCreditWithLimit: Bool {
        account.type == "credit" && account.creditLimit > 0
    }

    @ViewBuilder
    private var cardFrontAmounts: some View {
        let mainAmount: Double = isCreditWithLimit
            ? max(account.creditLimit - spentThisMonth, 0)
            : account.balance
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isCreditWithLimit ? "Limit left" : "Balance")
                    .font(.caption).foregroundStyle(LedgerTheme.cardTextSecondary)
                Text(mainAmount.asCurrency(account.currencyCode))
                    .font(.headline.bold()).foregroundStyle(LedgerTheme.cardTextPrimary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Spent this month").font(.caption).foregroundStyle(LedgerTheme.cardTextSecondary)
                Text(spentThisMonth.asCurrency(account.currencyCode))
                    .font(.subheadline.bold()).foregroundStyle(LedgerTheme.cardTextPrimary)
            }
        }
    }

    private var cardBack: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(account.name).font(.headline.bold()).foregroundStyle(LedgerTheme.cardTextPrimary).lineLimit(1)
                Spacer()
                Text("•••• \(last4)").font(.subheadline.bold().monospaced()).foregroundStyle(LedgerTheme.orange)
            }
            Rectangle().fill(Color.black.opacity(0.55)).frame(height: 34)
            HStack(alignment: .top, spacing: 16) {
                backStat(label: "Spent this month", value: spentThisMonth.asCurrency(account.currencyCode))
                if account.type == "credit" && account.creditLimit > 0 {
                    backStat(label: "Limit left", value: max(account.creditLimit - spentThisMonth, 0).asCurrency(account.currencyCode))
                } else {
                    backStat(label: "Balance", value: account.balance.asCurrency(account.currencyCode))
                }
                if account.dueDay > 0 {
                    backStat(label: "Due day", value: "\(account.dueDay)")
                }
            }
            Text("Tap to flip back · only the last 4 digits are stored")
                .font(.caption).foregroundStyle(LedgerTheme.cardTextSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func backStat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(LedgerTheme.cardTextSecondary)
            Text(value).font(.subheadline.bold()).foregroundStyle(LedgerTheme.cardTextPrimary).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

struct CardsCarouselView: View {
    let accounts: [AccountRecord]
    let spentByAccount: [String: Double]
    @State private var selected = 0

    var body: some View {
        VStack(spacing: 8) {
            if accounts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No cards yet").font(.headline).foregroundStyle(LedgerTheme.textPrimary)
                    Text("Add your first card in More → Cards & import, import a statement, or set up a card automation — your cards will appear here, swipeable.")
                        .font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .ledgerCard()
            } else {
                TabView(selection: $selected) {
                    ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                        BankCardVisual(account: account, spentThisMonth: spentByAccount[account.name] ?? 0, variant: index)
                            .scaleEffect(selected == index ? 1 : 0.94)
                            .opacity(selected == index ? 1 : 0.55)
                            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: selected)
                            .tag(index)
                            .padding(.horizontal, 4)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
                .frame(height: 238)
                HStack {
                    Text("Swipe to change card · tap card to flip")
                        .font(.caption).foregroundStyle(LedgerTheme.textMuted)
                    Spacer()
                    Text("\(min(selected + 1, accounts.count)) / \(accounts.count)")
                        .font(.caption.bold()).foregroundStyle(LedgerTheme.textSecondary)
                }
                .padding(.horizontal, 4)
            }
        }
    }
}
