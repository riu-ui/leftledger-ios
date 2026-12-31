import XCTest
@testable import Leftledger

final class RecurringDetectorTests: XCTestCase {

    func testDetectsMonthlySubscriptionAfterThreeCharges() {
        let txs = [
            TestSupport.transaction(date: TestSupport.date(2026, 10, 4), merchant: "Demo Streaming", amount: 65_000, category: .subscriptions),
            TestSupport.transaction(date: TestSupport.date(2026, 11, 4), merchant: "Demo Streaming", amount: 65_000, category: .subscriptions),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 4), merchant: "Demo Streaming", amount: 65_000, category: .subscriptions),
        ]
        let found = RecurringDetector.detect(from: txs)
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found[0].merchant, "Demo Streaming")
        XCTAssertEqual(found[0].interval, "monthly")
        XCTAssertEqual(found[0].occurrences, 3)
        XCTAssertEqual(found[0].amount, 65_000, accuracy: 0.001)
    }

    func testDetectsWeeklyCadence() {
        let txs = [
            TestSupport.transaction(date: TestSupport.date(2026, 12, 1), merchant: "Demo Coffee Shop", amount: 45_000),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 8), merchant: "Demo Coffee Shop", amount: 45_000),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 15), merchant: "Demo Coffee Shop", amount: 45_000),
        ]
        let found = RecurringDetector.detect(from: txs)
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found[0].interval, "weekly")
    }

    func testIgnoresFewerThanThreeChargesIrregularGapsAndIncome() {
        let two = [
            TestSupport.transaction(date: TestSupport.date(2026, 11, 4), merchant: "Demo Streaming", amount: 65_000),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 4), merchant: "Demo Streaming", amount: 65_000),
        ]
        XCTAssertTrue(RecurringDetector.detect(from: two).isEmpty)

        let irregular = [
            TestSupport.transaction(date: TestSupport.date(2026, 10, 1), merchant: "Demo Market", amount: 50_000),
            TestSupport.transaction(date: TestSupport.date(2026, 10, 4), merchant: "Demo Market", amount: 50_000),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 20), merchant: "Demo Market", amount: 50_000),
        ]
        XCTAssertTrue(RecurringDetector.detect(from: irregular).isEmpty)

        let income = [
            TestSupport.transaction(date: TestSupport.date(2026, 10, 1), merchant: "Demo Salary", amount: 8_500_000, kind: .income, category: .salary),
            TestSupport.transaction(date: TestSupport.date(2026, 11, 1), merchant: "Demo Salary", amount: 8_500_000, kind: .income, category: .salary),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 1), merchant: "Demo Salary", amount: 8_500_000, kind: .income, category: .salary),
        ]
        XCTAssertTrue(RecurringDetector.detect(from: income).isEmpty)
    }

    func testForecastUsesRecentHistoryWithoutInventingIncome() {
        let asOf = TestSupport.date(2026, 12, 15)
        let txs = [
            TestSupport.transaction(date: TestSupport.date(2026, 12, 1), merchant: "Demo Salary", amount: 8_500_000, kind: .income, category: .salary),
            TestSupport.transaction(date: TestSupport.date(2026, 12, 2), merchant: "Demo Rent", amount: 2_500_000, category: .housing),
        ]
        let forecast = ForecastEngine.forecast(transactions: txs, currentBalance: 12_450_000, asOf: asOf)
        XCTAssertGreaterThan(forecast.expectedIncome, 0)
        XCTAssertGreaterThan(forecast.expectedExpenses, 0)
        XCTAssertTrue(forecast.trendNote.contains("Low confidence"))
        XCTAssertEqual(forecast.runwayMonths, 12_450_000 / forecast.expectedExpenses, accuracy: 0.001)
    }
}
