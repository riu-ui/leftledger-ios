import SwiftData
import XCTest
@testable import Leftledger

final class DuplicateDetectionTests: XCTestCase {

    func testFingerprintIsStableForSameDayAmountMerchantAndAccount() {
        let morning = TestSupport.date(2026, 12, 3)
        let later = TestSupport.localCalendar.date(byAdding: .hour, value: 8, to: morning)!
        let a = DuplicateDetector.fingerprint(date: morning, amount: 45_000, merchant: "Demo Coffee Shop", accountName: "Primary")
        let b = DuplicateDetector.fingerprint(date: later, amount: 45_000, merchant: "DEMO COFFEE SHOP", accountName: "primary")
        XCTAssertEqual(a, b)
    }

    func testFuzzyDuplicateMatchesSameMerchantAndAmountWithinThreeDays() {
        let existing = TestSupport.transaction(date: TestSupport.date(2026, 12, 3), merchant: "Demo Coffee Shop", amount: 45_000)
        XCTAssertTrue(DuplicateDetector.isFuzzyDuplicate(
            candidateDate: TestSupport.date(2026, 12, 5),
            candidateAmount: 45_000,
            candidateMerchant: "Demo Coffee Shop",
            existing: existing
        ))
        XCTAssertFalse(DuplicateDetector.isFuzzyDuplicate(
            candidateDate: TestSupport.date(2026, 12, 8),
            candidateAmount: 45_000,
            candidateMerchant: "Demo Coffee Shop",
            existing: existing
        ))
        XCTAssertFalse(DuplicateDetector.isFuzzyDuplicate(
            candidateDate: TestSupport.date(2026, 12, 3),
            candidateAmount: 46_000,
            candidateMerchant: "Demo Coffee Shop",
            existing: existing
        ))
    }

    @MainActor
    func testReimportingSampleStatementReportsDuplicates() throws {
        let container = try TestSupport.makeContainer()
        let context = container.mainContext
        let parsed = ImportService.importCSV(try TestSupport.fixtureData("sample-statement.csv"))
        XCTAssertEqual(parsed.rows.count, 11)

        let first = ImportService.applyImport(
            parsed, source: .csvImport, accountName: "Primary",
            context: context, existing: [], learned: []
        )
        XCTAssertEqual(first.inserted, 11)
        XCTAssertEqual(first.duplicates, 0)

        let stored = try context.fetch(FetchDescriptor<TransactionRecord>())
        XCTAssertEqual(stored.count, 11)

        let second = ImportService.applyImport(
            parsed, source: .csvImport, accountName: "Primary",
            context: context, existing: stored, learned: []
        )
        XCTAssertEqual(second.inserted, 0)
        XCTAssertEqual(second.duplicates, 11)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TransactionRecord>()).count, 11)
    }

    @MainActor
    func testReimportingSemicolonFixtureReportsDuplicates() throws {
        let container = try TestSupport.makeContainer()
        let context = container.mainContext
        let parsed = ImportService.importCSV(try TestSupport.fixtureData("indonesian-semicolon.csv"))

        let first = ImportService.applyImport(
            parsed, source: .csvImport, accountName: "Primary",
            context: context, existing: [], learned: []
        )
        XCTAssertEqual(first.inserted, 3)
        XCTAssertEqual(first.duplicates, 0)

        let stored = try context.fetch(FetchDescriptor<TransactionRecord>())
        let second = ImportService.applyImport(
            parsed, source: .csvImport, accountName: "Primary",
            context: context, existing: stored, learned: []
        )
        XCTAssertEqual(second.inserted, 0)
        XCTAssertEqual(second.duplicates, 3)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TransactionRecord>()).count, 3)
    }
}
