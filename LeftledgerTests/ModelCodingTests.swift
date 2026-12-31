import XCTest
@testable import Leftledger

final class ModelCodingTests: XCTestCase {

    func testLedgerEnumsRoundTripThroughJSON() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        for kind in TransactionKind.allCases {
            let data = try encoder.encode(kind)
            XCTAssertEqual(try decoder.decode(TransactionKind.self, from: data), kind)
        }
        for source in TransactionSource.allCases {
            let data = try encoder.encode(source)
            XCTAssertEqual(try decoder.decode(TransactionSource.self, from: data), source)
        }
        for status in SyncStatus.allCases {
            let data = try encoder.encode(status)
            XCTAssertEqual(try decoder.decode(SyncStatus.self, from: data), status)
        }
        for category in LedgerCategory.allCases {
            let data = try encoder.encode(category)
            XCTAssertEqual(try decoder.decode(LedgerCategory.self, from: data), category)
        }
    }

    func testTransactionRecordDefaultsToIDRAndPositiveAmount() {
        let tx = TestSupport.transaction(
            date: TestSupport.date(2026, 12, 3),
            merchant: "Demo Coffee Shop",
            amount: -45_000,
            kind: .expense,
            category: .dining
        )
        XCTAssertEqual(tx.currencyCode, "IDR")
        XCTAssertEqual(tx.amount, 45_000, accuracy: 0.001)
        XCTAssertEqual(tx.signedAmount, -45_000, accuracy: 0.001)
        XCTAssertEqual(tx.kind, .expense)
        XCTAssertEqual(tx.category, .dining)
        XCTAssertEqual(tx.source, .csvImport)
    }

    func testAccountRecordKeepsOnlyLastFourDigits() {
        let account = AccountRecord(name: "Demo Card", institution: "Demo", type: "card", last4: "xx123456")
        XCTAssertEqual(account.last4, "3456")
        XCTAssertEqual(account.currencyCode, "IDR")
    }

    func testIncomeCategoriesAreSalaryAndOtherIncome() {
        XCTAssertTrue(LedgerCategory.salary.isIncome)
        XCTAssertTrue(LedgerCategory.otherIncome.isIncome)
        XCTAssertFalse(LedgerCategory.groceries.isIncome)
        XCTAssertFalse(LedgerCategory.transfer.isIncome)
    }
}
