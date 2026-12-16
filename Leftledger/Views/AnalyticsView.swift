import SwiftUI
import SwiftData
import Charts

struct AnalyticsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    @State private var monthOffset = 0
    @State private var showReport = false

    private var month: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var monthTx: [TransactionRecord] {
        var result: [TransactionRecord] = []
        for tx in transactions {
            if Calendar.current.isDate(tx.date, equalTo: month, toGranularity: .month) {
                result.append(tx)
            }
        }
        return result
    }

    private struct CategorySlice: Identifiable {
        let category: LedgerCategory
        let amount: Double
        let colorIndex: Int
        var id: LedgerCategory { category }
    }

    private var categorySlices: [CategorySlice] {
        var totals: [LedgerCategory: Double] = [:]
        for tx in monthTx where tx.kind == .expense {
            totals[tx.category, default: 0] += tx.amount
        }
        var pairs: [(category: LedgerCategory, amount: Double)] = []
        for (category, amount) in totals {
            pairs.append((category: category, amount: amount))
        }
        pairs.sort { $0.amount > $1.amount }
        var slices: [CategorySlice] = []
        for (index, pair) in pairs.enumerated() {
            slices.append(CategorySlice(category: pair.category, amount: pair.amount, colorIndex: index))
        }
        return slices
    }

    private struct DaySpend: Identifiable {
        let day: Date
        let amount: Double
        var id: Date { day }
    }

    private var dailySpend: [DaySpend] {
        let cal: Calendar = Calendar.current
        var days: [Date: Double] = [:]
        for tx in monthTx where tx.kind == .expense {
            days[cal.startOfDay(for: tx.date), default: 0] += tx.amount
        }
        let sortedDays: [Date] = days.keys.sorted()
        var result: [DaySpend] = []
        for day in sortedDays {
            result.append(DaySpend(day: day, amount: days[day] ?? 0))
        }
        return result
    }

    private var income: Double {
        var sum: Double = 0
        for tx in monthTx where tx.kind == .income { sum += tx.amount }
        return sum
    }

    private var expenses: Double {
        var sum: Double = 0
        for tx in monthTx where tx.kind == .expense { sum += tx.amount }
        return sum
    }

    private func sliceColor(_ index: Int) -> Color {
        let palette: [Color] = [LedgerTheme.orange, LedgerTheme.orangeSoft, LedgerTheme.taupe,
                                LedgerTheme.textSecondary, LedgerTheme.textMuted, LedgerTheme.emeraldDeep]
        return palette[index % palette.count]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    monthStepper
                    statRow
                    SpendingCalendarView(transactions: transactions, month: month)
                    if categorySlices.isEmpty {
                        Text("No spending in \(month.monthYearLabel) yet. Import a statement to see analytics here.")
                            .font(.subheadline).foregroundStyle(LedgerTheme.textSecondary).ledgerCard()
                    } else {
                        categoryCard
                        dailyCard
                    }
                    reportButton
                }
                .padding()
            }
            .navigationTitle("Analytics")
            .ledgerNavBar()
            .sheet(isPresented: $showReport) { ReportView(month: month) }
        }
    }

    @ViewBuilder
    private var monthStepper: some View {
        HStack {
            Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(month.monthYearLabel).font(.headline).foregroundStyle(LedgerTheme.textPrimary)
            Spacer()
            Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }
                .disabled(monthOffset >= 0).opacity(monthOffset >= 0 ? 0.3 : 1)
        }
        .foregroundStyle(LedgerTheme.emerald)
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private var statRow: some View {
        let net: Double = income - expenses
        HStack(spacing: 12) {
            StatCard(label: "Income", value: income.asCurrency(), tint: LedgerTheme.income)
            StatCard(label: "Expenses", value: expenses.asCurrency(), tint: LedgerTheme.expense)
            StatCard(label: "Net", value: net.asCurrency(), tint: net >= 0 ? LedgerTheme.emerald : LedgerTheme.danger)
        }
    }

    @ViewBuilder
    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Spending by category")
            categoryChart
            ForEach(categorySlices) { slice in
                categoryRow(slice)
            }
        }
        .ledgerCard()
    }

    @ViewBuilder
    private var categoryChart: some View {
        Chart(categorySlices) { slice in
            SectorMark(angle: .value("Amount", slice.amount), innerRadius: .ratio(0.55), angularInset: 2)
                .foregroundStyle(sliceColor(slice.colorIndex))
        }
        .frame(height: 220)
    }

    @ViewBuilder
    private func categoryRow(_ slice: CategorySlice) -> some View {
        let share: Double = slice.amount / max(expenses, 1)
        VStack(spacing: 6) {
            HStack {
                Image(systemName: slice.category.systemImage).foregroundStyle(LedgerTheme.emerald).frame(width: 22)
                Text(slice.category.displayName).foregroundStyle(LedgerTheme.textPrimary)
                Spacer()
                Text(slice.amount.asCurrency()).bold().foregroundStyle(LedgerTheme.textPrimary)
                Text(String(format: "%.0f%%", share * 100)).font(.caption).foregroundStyle(LedgerTheme.textSecondary).frame(width: 38, alignment: .trailing)
            }
            .font(.subheadline)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule().fill(LedgerTheme.silverGradient).frame(width: geo.size.width * min(share, 1))
                }
            }
            .frame(height: 7)
        }
    }

    @ViewBuilder
    private var dailyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Daily spending")
            Chart(dailySpend) { entry in
                BarMark(x: .value("Day", entry.day, unit: .day), y: .value("Spent", entry.amount))
                    .foregroundStyle(LedgerTheme.emerald.gradient)
            }
            .frame(height: 140)
        }
        .ledgerCard()
    }

    @ViewBuilder
    private var reportButton: some View {
        Button { showReport = true } label: {
            Label("Monthly report — \(month.monthYearLabel)", systemImage: "doc.text")
                .frame(maxWidth: .infinity).padding()
                .background(LedgerTheme.surface).foregroundStyle(LedgerTheme.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
}

struct ReportView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TransactionRecord.date, order: .reverse) private var transactions: [TransactionRecord]
    let month: Date
    @State private var shareURL: URL? = nil
    @State private var showShare = false

    private var report: ReportService.MonthlyReport { ReportService.monthlyReport(for: month, transactions: transactions) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(month.monthYearLabel).font(.title2.bold()).foregroundStyle(LedgerTheme.textPrimary)
                    HStack(spacing: 12) {
                        StatCard(label: "Income", value: report.income.asCurrency(), tint: LedgerTheme.income)
                        StatCard(label: "Expenses", value: report.expenses.asCurrency(), tint: LedgerTheme.expense)
                    }
                    StatCard(label: "Net", value: report.net.asCurrency(), tint: report.net >= 0 ? LedgerTheme.emerald : LedgerTheme.danger)
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "By category · \(report.transactionCount) transactions")
                        ForEach(report.byCategory, id: \.0) { cat, amt in
                            HStack { Text(cat.displayName).foregroundStyle(LedgerTheme.textPrimary); Spacer(); Text(amt.asCurrency()).bold().foregroundStyle(LedgerTheme.textPrimary) }.font(.subheadline)
                        }
                    }.ledgerCard()
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Top merchants")
                        ForEach(report.topMerchants, id: \.0) { m, amt in
                            HStack { Text(m).foregroundStyle(LedgerTheme.textPrimary); Spacer(); Text(amt.asCurrency()).foregroundStyle(LedgerTheme.textSecondary) }.font(.subheadline)
                        }
                    }.ledgerCard()
                    HStack(spacing: 12) {
                        Button("Export CSV") { exportCSV() }.buttonStyle(.borderedProminent).tint(LedgerTheme.emerald).foregroundStyle(.black)
                        Button("Export PDF") { exportPDF() }.buttonStyle(.bordered)
                    }
                }
                .padding()
            }
            .navigationTitle("Report")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showShare) {
                if let url = shareURL { ShareSheet(url: url) }
            }
        }
    }

    private func exportCSV() {
        let csv = ReportService.csv(for: transactions.filter { Calendar.current.isDate($0.date, equalTo: month, toGranularity: .month) })
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("leftledger-\(UUID().uuidString).csv")
        try? csv.write(to: url, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        shareURL = url; showShare = true
    }
    private func exportPDF() {
        let data = ReportService.pdf(for: report)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("leftledger-\(UUID().uuidString).pdf")
        try? data.write(to: url, options: [.completeFileProtection])
        shareURL = url; showShare = true
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
