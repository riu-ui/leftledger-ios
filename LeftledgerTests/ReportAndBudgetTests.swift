import XCTest
@testable import Leftledger

final class ReportAndBudgetTests: XCTestCase {

    private var december: Date { TestSupport.date(2026, 12, 1) }

    private var sampleMonth: [TransactionRecord] {
        [
            TestSupport.transaction(date: TestSupport.date(2026, 12, 1), merchant: "Demo Salary", amount: 8_500_000, kind: .income, category: .salary),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 1), merchant: "Demo Rent", amount: 2_500_000, category: .housing),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 2), merchant: "Demo Grocery Store", amount: 286_000, category: .groceries),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 3), merchant: "Demo Coffee Shop", amount: 45_000, category: .dining),
            TestSupport.transaction(date: TestSupport.date(2026, 11, 4), merchant: "Demo Streaming", amount: 65_000, category: .subscriptions),
        ]
    }

    func testMonthlyReportTotalsIncomeExpensesAndNet() {
        let report = ReportService.monthlyReport(for: december, transactions: sampleMonth)
        XCTAssertEqual(report.transactionCount, 4)
        XCTAssertEqual(report.income, 8_500_000, accuracy: 0.001)
        XCTAssertEqual(report.expenses, 2_500_000 + 286_000 + 45_000, accuracy: 0.001)
        XCTAssertEqual(report.net, 8_500_000 - (2_500_000 + 286_000 + 45_000), accuracy: 0.001)
        XCTAssertEqual(report.byCategory.first?.0, .housing)
        XCTAssertEqual(report.byCategory.first?.1 ?? 0, 2_500_000, accuracy: 0.001)
        XCTAssertEqual(report.topMerchants.first?.0, "Demo Rent")
    }

    func testYearlySummaryReturnsTwelveMonths() {
        let months = ReportService.yearlySummary(year: 2026, transactions: sampleMonth)
        XCTAssertEqual(months.count, 12)
        XCTAssertEqual(months[10].expenses, 65_000, accuracy: 0.001)
        XCTAssertEqual(months[11].income, 8_500_000, accuracy: 0.001)
        XCTAssertEqual(months[0].transactionCount, 0)
    }

    func testCSVExportIncludesHeaderAndSortedRows() {
        let csv = ReportService.csv(for: sampleMonth)
        XCTAssertTrue(csv.hasPrefix("Date,Merchant,Description,Category,Kind,Amount,Currency,Source,Sync Status,Account"))
        XCTAssertTrue(csv.contains("Demo Salary"))
        XCTAssertTrue(csv.contains("8500000.00"))
        XCTAssertTrue(csv.contains("IDR"))
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 6)
    }

    func testPDFExportProducesDocumentBytes() {
        let report = ReportService.monthlyReport(for: december, transactions: sampleMonth)
        let pdf = ReportService.pdf(for: report)
        XCTAssertGreaterThan(pdf.count, 100)
        XCTAssertEqual(String(data: pdf.prefix(4), encoding: .ascii), "%PDF")
    }

    func testBudgetRemainingAndLeftToSpendMath() {
        let groceries = BudgetRecord(category: .groceries, monthlyLimit: 1_500_000, monthStart: december)
        let dining = BudgetRecord(category: .dining, monthlyLimit: 800_000, monthStart: december)
        let spentGroceries = sampleMonth.filter { $0.category == .groceries && $0.kind == .expense }.map(\.amount).reduce(0, +)
        let spentDining = sampleMonth.filter { $0.category == .dining && $0.kind == .expense }.map(\.amount).reduce(0, +)
        XCTAssertEqual(max(groceries.monthlyLimit - spentGroceries, 0), 1_214_000, accuracy: 0.001)
        XCTAssertEqual(max(dining.monthlyLimit - spentDining, 0), 755_000, accuracy: 0.001)

        let limit = groceries.monthlyLimit + dining.monthlyLimit
        let spent = spentGroceries + spentDining
        let leftToSpend = max(limit - spent, 0)
        XCTAssertEqual(leftToSpend, 1_969_000, accuracy: 0.001)
        XCTAssertEqual(spent / limit, 331_000 / 2_300_000, accuracy: 0.0001)
    }

    func testSubscriptionMonthlyCostNormalisesIntervals() {
        let weekly = SubscriptionRecord(merchant: "Demo Coffee", amount: 45_000, interval: "weekly", nextDate: december, category: .dining)
        let monthly = SubscriptionRecord(merchant: "Demo Streaming", amount: 65_000, interval: "monthly", nextDate: december, category: .subscriptions)
        let yearly = SubscriptionRecord(merchant: "Demo Domain", amount: 120_000, interval: "yearly", nextDate: december, category: .subscriptions)
        XCTAssertEqual(weekly.monthlyCost, 45_000 * 52 / 12, accuracy: 0.001)
        XCTAssertEqual(monthly.monthlyCost, 65_000, accuracy: 0.001)
        XCTAssertEqual(yearly.monthlyCost, 10_000, accuracy: 0.001)
    }
}
