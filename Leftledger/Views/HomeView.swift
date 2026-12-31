import SwiftUI
import SwiftData
import Charts

struct HomeView: View {
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    @Query private var accounts: [AccountRecord]
    @Query private var subscriptions: [SubscriptionRecord]
    @Query private var budgets: [BudgetRecord]
    @State private var showImporter = false
    @State private var showAutomation = false
    @State private var showReceiptScan = false

    private var balance: Double { accounts.map(\.balance).reduce(0, +) }
    private var monthIncome: Double { transactions.filter { $0.kind == .income && Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }.map(\.amount).reduce(0, +) }
    private var monthSpent: Double { transactions.filter { $0.kind == .expense && Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }.map(\.amount).reduce(0, +) }
    private var forecast: ForecastEngine.Forecast { ForecastEngine.forecast(transactions: transactions, currentBalance: balance) }
    private var recent: [TransactionRecord] { Array(transactions.prefix(5)) }
    private var spentByAccount: [String: Double] {
        var out: [String: Double] = [:]
        for tx in transactions where tx.kind == .expense && Calendar.current.isDate(tx.date, equalTo: Date(), toGranularity: .month) { out[tx.accountName, default: 0] += tx.amount }
        return out
    }
    private var currentBudgets: [BudgetRecord] { budgets.filter { Calendar.current.isDate($0.monthStart, equalTo: Date(), toGranularity: .month) } }
    private var budgetLimit: Double { currentBudgets.map(\.monthlyLimit).reduce(0, +) }
    private var budgetSpent: Double {
        let categories = Set(currentBudgets.map(\.category))
        return transactions.filter { $0.kind == .expense && categories.contains($0.category) && Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }.map(\.amount).reduce(0, +)
    }
    private var leftToSpend: Double { budgetLimit > 0 ? max(budgetLimit - budgetSpent, 0) : max(balance, 0) }
    private var daysLeft: Int {
        let cal = Calendar.current
        return max((cal.range(of: .day, in: .month, for: Date())?.count ?? 30) - cal.component(.day, from: Date()) + 1, 1)
    }
    private var safePerDay: Double { budgetLimit > 0 ? leftToSpend / Double(daysLeft) : forecast.dailySafeSpend }
    private var budgetProgress: Double { budgetLimit > 0 ? budgetSpent / budgetLimit : 0 }
    private var paceText: String {
        guard budgetLimit > 0 else { return "Set a budget to unlock pace tracking" }
        let day = Double(Calendar.current.component(.day, from: Date()))
        let days = Double(Calendar.current.range(of: .day, in: .month, for: Date())?.count ?? 30)
        return budgetProgress <= day / days ? "On pace" : "Spending faster than pace"
    }
    private var topCategory: (LedgerCategory, Double)? {
        Dictionary(grouping: transactions.filter { $0.kind == .expense && Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }, by: \.category)
            .mapValues { $0.map(\.amount).reduce(0, +) }
            .max { $0.value < $1.value }
            .map { ($0.key, $0.value) }
    }
    private var upcomingSubscriptions: [SubscriptionRecord] { subscriptions.filter(\.isActive).sorted { $0.nextDate < $1.nextDate } }
    private var monthlySeries: [(String, Double)] {
        let cal = Calendar.current
        return (0..<6).reversed().compactMap { offset in
            guard let m = cal.date(byAdding: .month, value: -offset, to: Date()) else { return nil }
            let spent = transactions.filter { $0.kind == .expense && cal.isDate($0.date, equalTo: m, toGranularity: .month) }.map(\.amount).reduce(0, +)
            let f = DateFormatter(); f.dateFormat = "MMM"
            return (f.string(from: m), spent)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    hero
                    quickActions
                    cards
                    recentCard
                    monthStats
                    subscriptionsCard
                    spendingTrend
                    forecastCard
                    SpendingCalendarView(transactions: transactions, month: Date())
                }
                .padding()
            }
            .background(LedgerAuroraBackground())
            .navigationTitle("Leftledger")
            .ledgerNavBar()
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showImporter = true } label: { Image(systemName: "plus.circle.fill").foregroundStyle(LedgerTheme.emerald) }.accessibilityLabel("Import statement") } }
            .sheet(isPresented: $showImporter) { ImportSheetView() }
            .sheet(isPresented: $showAutomation) { AutomationView() }
            .sheet(isPresented: $showReceiptScan) { ReceiptScanView() }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(Date().monthYearLabel.uppercased()).font(.caption.bold()).tracking(1.2).foregroundStyle(LedgerTheme.textMuted)
                Text("See what's left before you spend it.").font(.title3.bold()).foregroundStyle(LedgerTheme.textPrimary)
            }
            Spacer()
            Label("Local", systemImage: "lock.shield.fill")
                .font(.caption.bold()).foregroundStyle(LedgerTheme.textPrimary)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1))
        }
    }

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            Circle().fill(LedgerTheme.orange.opacity(0.16)).frame(width: 240, height: 240).offset(x: 230, y: -150)
            Circle().stroke(LedgerTheme.taupe.opacity(0.22), lineWidth: 1).frame(width: 320, height: 320).offset(x: 210, y: -190)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(budgetLimit > 0 ? "LEFT TO SPEND" : "TOTAL BALANCE").font(.caption.bold()).tracking(1.4).foregroundStyle(LedgerTheme.textSecondary)
                        Text(leftToSpend.asCurrency()).font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(LedgerTheme.orangeGradient).lineLimit(1).minimumScaleFactor(0.65)
                        Text("\(safePerDay.asCurrency()) safe to spend per day · \(daysLeft) days left").font(.subheadline.bold()).foregroundStyle(LedgerTheme.emerald)
                    }
                    Spacer()
                    if budgetLimit > 0 { PaceRingView(progress: budgetProgress, label: "used") }
                }
                HStack(spacing: 8) {
                    Label(paceText, systemImage: paceText == "On pace" ? "checkmark.circle.fill" : "gauge.with.dots.needle.50percent")
                    Text("·")
                    Text(forecast.trendNote).lineLimit(1)
                }.font(.caption.bold()).foregroundStyle(LedgerTheme.textSecondary)
                if budgetLimit == 0 {
                    NavigationLink(destination: BudgetsView()) {
                        Label("Set your first budget", systemImage: "target")
                            .font(.caption.bold()).foregroundStyle(.black)
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .background(LedgerTheme.silverGradient).clipShape(Capsule())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ledgerHeroLightCard()
        .clipShape(RoundedRectangle(cornerRadius: LedgerTheme.cornerRadius, style: .continuous))
    }

    private var quickActions: some View {
        HStack(spacing: 10) {
            Button { showReceiptScan = true } label: { quickLabel(title: "Scan receipt", icon: "doc.viewfinder", highlighted: true) }
            Button { showImporter = true } label: { quickLabel(title: "Import", icon: "tray.and.arrow.down.fill") }
            Button { showAutomation = true } label: { quickLabel(title: "Automate", icon: "bolt.fill") }
            NavigationLink(destination: TransactionsView()) { quickLabel(title: "Activity", icon: "list.bullet.rectangle.fill") }
        }
    }

    private func quickLabel(title: String, icon: String, highlighted: Bool = false) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon).font(.headline).foregroundStyle(highlighted ? .black : LedgerTheme.orange)
            Text(title).font(.caption.bold()).foregroundStyle(highlighted ? .black : LedgerTheme.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 44).padding(.vertical, 13)
        .background(highlighted ? AnyShapeStyle(LedgerTheme.orangeGradient) : AnyShapeStyle(.ultraThinMaterial))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(LinearGradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .shadow(color: .black.opacity(0.30), radius: 10, x: 0, y: 5)
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { SectionHeader(title: "Your cards"); Spacer(); Text("\(accounts.count) accounts").font(.caption).foregroundStyle(LedgerTheme.textMuted) }
            CardsCarouselView(accounts: accounts, spentByAccount: spentByAccount)
        }
    }

    private var monthStats: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                StatCard(label: "Income", value: "+\(monthIncome.asCurrency())", tint: LedgerTheme.income, icon: "arrow.up.right", detail: "This month")
                StatCard(label: "Expenses", value: "−\(monthSpent.asCurrency())", tint: LedgerTheme.textPrimary, icon: "arrow.down.right", detail: "This month")
            }
            HStack(spacing: 12) {
                StatCard(label: "Net", value: (monthIncome - monthSpent).asCurrency(), tint: LedgerTheme.emerald, icon: "scale.3d", detail: monthIncome >= monthSpent ? "Positive cashflow" : "Spending above income")
                StatCard(label: "Top category", value: topCategory?.1.asCurrency() ?? "—", tint: LedgerTheme.textPrimary, icon: topCategory?.0.systemImage ?? "chart.pie.fill", detail: topCategory?.0.displayName ?? "No spending yet")
            }
        }
    }

    private var forecastCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Cashflow forecast")
            HStack(spacing: 12) {
                StatCard(label: "Projected month-end", value: forecast.projectedMonthEndBalance.asCurrency(), tint: LedgerTheme.textPrimary, icon: "calendar.badge.clock")
                StatCard(label: "Runway", value: forecast.runwayMonths >= 99 ? "—" : String(format: "%.1f mo", forecast.runwayMonths), tint: LedgerTheme.emerald, icon: "road.lanes")
            }
            Text("Based on your real imported and automated transactions — computed on this iPhone.").font(.caption).foregroundStyle(LedgerTheme.textSecondary)
        }
    }

    private var spendingTrend: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { SectionHeader(title: "Spending — last 6 months"); Spacer(); Text(monthSpent.asCurrency()).font(.caption.bold()).foregroundStyle(LedgerTheme.textSecondary) }
            Chart(monthlySeries, id: \.0) { month, spent in
                BarMark(x: .value("Month", month), y: .value("Spent", spent)).foregroundStyle(LedgerTheme.silverGradient).cornerRadius(7)
            }
            .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().foregroundStyle(LedgerTheme.textMuted) } }
            .chartXAxis { AxisMarks { AxisValueLabel().foregroundStyle(LedgerTheme.textMuted) } }
            .frame(height: 165)
        }.ledgerCard()
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { SectionHeader(title: "Recent activity"); Spacer(); NavigationLink("See all", destination: TransactionsView()).font(.caption.bold()) }
            if recent.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "tray.and.arrow.down.fill").font(.title2).foregroundStyle(LedgerTheme.emerald)
                    Text("Your money story starts with one statement.").font(.headline).foregroundStyle(LedgerTheme.textPrimary)
                    Text("Import CSV, XLSX or PDF. Leftledger categorises, deduplicates and builds the picture automatically.").font(.subheadline).foregroundStyle(LedgerTheme.textSecondary)
                    HStack(spacing: 10) {
                        Button("Scan receipt") { showReceiptScan = true }.buttonStyle(.borderedProminent).tint(LedgerTheme.emerald).foregroundStyle(.black)
                        Button("Import statement") { showImporter = true }.buttonStyle(.bordered).tint(LedgerTheme.orange)
                    }
                }
            } else {
                ForEach(recent) { tx in TransactionRowView(tx: tx) }
            }
        }.ledgerCard()
    }

    @ViewBuilder private var subscriptionsCard: some View {
        if !upcomingSubscriptions.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeader(title: "Coming up"); Spacer()
                    Text("\(upcomingSubscriptions.map(\.monthlyCost).reduce(0, +).asCurrency()) / month").font(.caption.bold()).foregroundStyle(LedgerTheme.textSecondary)
                }
                ForEach(Array(upcomingSubscriptions.prefix(3))) { sub in
                    HStack(spacing: 12) {
                        ZStack { RoundedRectangle(cornerRadius: 12).fill(LedgerTheme.emeraldSoft).frame(width: 42, height: 42); Image(systemName: sub.category.systemImage).foregroundStyle(LedgerTheme.emerald) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sub.merchant).font(.subheadline.bold()).foregroundStyle(LedgerTheme.textPrimary)
                            Text("Next \(sub.nextDate.shortDateLabel) · \(sub.interval)").font(.caption).foregroundStyle(LedgerTheme.textSecondary)
                        }
                        Spacer()
                        Text(sub.amount.asCurrency()).font(.subheadline.bold()).foregroundStyle(LedgerTheme.textPrimary)
                    }
                }
            }.ledgerCard()
        }
    }
}
