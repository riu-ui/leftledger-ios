import Foundation
import SwiftData

/// Clearly-labelled DEMO data. Never mixed with real imports: every row
/// has source == .demo and account "Demo". Deletable in one tap in Settings.
/// This exists so the charts, budgets and AI can be previewed before the
/// first real statement import — it is not presented as real money.
enum SampleData {
    @MainActor
    static func loadDemo(context: ModelContext) {
        guard (try? context.fetchCount(FetchDescriptor<TransactionRecord>())) == 0 else { return }
        let cal = Calendar.current
        let now = Date()
        func d(_ monthsAgo: Int, _ day: Int) -> Date {
            cal.date(byAdding: .month, value: -monthsAgo, to: now).flatMap {
                cal.date(from: DateComponents(year: cal.component(.year, from: $0), month: cal.component(.month, from: $0), day: day))
            } ?? now
        }
        let rows: [(Date, String, Double, TransactionKind, LedgerCategory)] = [
            (d(0, 1), "Demo Salary", 8_500_000, .income, .salary),
            (d(1, 1), "Demo Salary", 8_500_000, .income, .salary),
            (d(2, 1), "Demo Salary", 8_500_000, .income, .salary),
            (d(0, 2), "Demo Grocery Store", 286_000, .expense, .groceries),
            (d(0, 5), "Demo Market", 154_000, .expense, .groceries),
            (d(0, 3), "Demo Coffee Shop", 45_000, .expense, .dining),
            (d(0, 7), "Demo Restaurant", 118_000, .expense, .dining),
            (d(0, 4), "Demo Streaming", 65_000, .expense, .subscriptions),
            (d(0, 4), "Demo Music", 49_000, .expense, .subscriptions),
            (d(0, 6), "Demo Fuel", 200_000, .expense, .transport),
            (d(0, 8), "Demo Ride", 38_000, .expense, .transport),
            (d(0, 1), "Demo Rent", 2_500_000, .expense, .housing),
            (d(0, 10), "Demo Internet", 299_000, .expense, .utilities),
            (d(0, 9), "Demo Online Store", 179_000, .expense, .shopping),
            (d(1, 2), "Demo Grocery Store", 301_000, .expense, .groceries),
            (d(1, 4), "Demo Streaming", 65_000, .expense, .subscriptions),
            (d(1, 4), "Demo Music", 49_000, .expense, .subscriptions),
            (d(1, 1), "Demo Rent", 2_500_000, .expense, .housing),
            (d(2, 4), "Demo Streaming", 65_000, .expense, .subscriptions),
            (d(2, 1), "Demo Rent", 2_500_000, .expense, .housing),
        ]
        for (date, merchant, amount, kind, cat) in rows {
            let fp = DuplicateDetector.fingerprint(date: date, amount: amount, merchant: merchant, accountName: "Demo")
            context.insert(TransactionRecord(date: date, merchant: merchant, rawDescription: merchant,
                                          amount: amount, kind: kind, category: cat,
                                          currencyCode: "IDR", source: .demo, syncStatus: .imported,
                                          accountName: "Demo", fingerprint: fp))
        }
        context.insert(AccountRecord(name: "Demo Account", institution: "Demo", balance: 12_450_000, currencyCode: "IDR", isDemo: true))
        // Generic demo cards for the swipeable carousel. Balance 0 so they don't change the
        // demo total — they exist so "swipe left / right" can be tried
        // before any real card is connected. Deleted with demo data.
        context.insert(AccountRecord(name: "Demo Card A •••• 1234", institution: "Demo", type: "card", balance: 0, currencyCode: "IDR", isDemo: true))
        context.insert(AccountRecord(name: "Demo Card B •••• 5678", institution: "Demo", type: "card", balance: 0, currencyCode: "IDR", isDemo: true))
        context.insert(AccountRecord(name: "Demo Card C •••• 9012", institution: "Demo", type: "card", balance: 0, currencyCode: "IDR", isDemo: true))
        context.insert(BudgetRecord(category: .groceries, monthlyLimit: 1_500_000, monthStart: now.startOfMonth(), isDemo: true))
        context.insert(BudgetRecord(category: .dining, monthlyLimit: 800_000, monthStart: now.startOfMonth(), isDemo: true))
        context.insert(SubscriptionRecord(merchant: "Demo Streaming", amount: 65_000, interval: "monthly", nextDate: cal.date(byAdding: .month, value: 1, to: now) ?? now, category: .subscriptions, isDemo: true))
        context.insert(SubscriptionRecord(merchant: "Demo Music", amount: 49_000, interval: "monthly", nextDate: cal.date(byAdding: .month, value: 1, to: now) ?? now, category: .subscriptions, isDemo: true))
        try? context.save()
    }

    @MainActor
    static func clearDemo(context: ModelContext, transactions: [TransactionRecord]) {
        for tx in transactions where tx.source == .demo { context.delete(tx) }
        for a in (try? context.fetch(FetchDescriptor<AccountRecord>())) ?? [] where a.isDemo { context.delete(a) }
        for b in (try? context.fetch(FetchDescriptor<BudgetRecord>())) ?? [] where b.isDemo { context.delete(b) }
        for sub in (try? context.fetch(FetchDescriptor<SubscriptionRecord>())) ?? [] where sub.isDemo { context.delete(sub) }
        try? context.save()
    }
}
