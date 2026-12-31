import Foundation
import PDFKit
import SwiftData
import UIKit
import XCTest
@testable import Leftledger

enum TestSupport {
    static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone.current
        return calendar
    }

    static func fixtureURL(_ name: String, file: StaticString = #filePath) -> URL {
        let bundle = Bundle(for: BundleToken.self)
        if let url = bundle.url(forResource: name, withExtension: nil)
            ?? bundle.url(forResource: (name as NSString).deletingPathExtension,
                          withExtension: (name as NSString).pathExtension) {
            return url
        }
        XCTFail("Missing fixture \(name) in test bundle", file: file)
        return URL(fileURLWithPath: "/dev/null")
    }

    static func fixtureData(_ name: String) throws -> Data {
        try Data(contentsOf: fixtureURL(name))
    }

    static func fixtureText(_ name: String) throws -> String {
        try String(contentsOf: fixtureURL(name), encoding: .utf8)
    }

    static func ymd(_ date: Date) -> (year: Int, month: Int, day: Int) {
        let parts = localCalendar.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        localCalendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    static func makePDF(from text: String) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        return renderer.pdfData { context in
            context.beginPage()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
            ]
            var y: CGFloat = 48
            for line in text.components(separatedBy: .newlines) where !line.isEmpty {
                line.draw(at: CGPoint(x: 48, y: y), withAttributes: attrs)
                y += 20
            }
        }
    }

    @MainActor
    static func makeContainer() throws -> ModelContainer {
        let schema = Schema([
            TransactionRecord.self, AccountRecord.self, BudgetRecord.self,
            SubscriptionRecord.self, MerchantRule.self, BankConnection.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [config])
    }

    static func transaction(
        date: Date,
        merchant: String,
        amount: Double,
        kind: TransactionKind = .expense,
        category: LedgerCategory = .uncategorized,
        accountName: String = "Primary"
    ) -> TransactionRecord {
        TransactionRecord(
            date: date,
            merchant: merchant,
            rawDescription: merchant,
            amount: amount,
            kind: kind,
            category: category,
            source: .csvImport,
            accountName: accountName,
            fingerprint: DuplicateDetector.fingerprint(
                date: date, amount: amount, merchant: merchant, accountName: accountName
            )
        )
    }
}

private final class BundleToken {}
