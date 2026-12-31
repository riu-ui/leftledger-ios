import XCTest
@testable import Leftledger

final class ImportServiceTests: XCTestCase {

    func testParseDateUsesDayFirstSlashDates() {
        let date = ImportService.parseDate("01/12/2026")
        XCTAssertNotNil(date)
        XCTAssertEqual(TestSupport.ymd(date!).day, 1)
        XCTAssertEqual(TestSupport.ymd(date!).month, 12)
        XCTAssertEqual(TestSupport.ymd(date!).year, 2026)
    }

    func testParseDateAcceptsDashDotAndISOFormats() {
        XCTAssertEqual(TestSupport.ymd(ImportService.parseDate("03-12-2026")!).day, 3)
        XCTAssertEqual(TestSupport.ymd(ImportService.parseDate("05.12.2026")!).month, 12)
        XCTAssertEqual(TestSupport.ymd(ImportService.parseDate("2026-12-10")!).day, 10)
    }

    func testParseDateAcceptsIndonesianMonthNames() {
        let abbreviated = ImportService.parseDate("03 Des 2026")
        XCTAssertNotNil(abbreviated)
        XCTAssertEqual(TestSupport.ymd(abbreviated!).day, 3)
        XCTAssertEqual(TestSupport.ymd(abbreviated!).month, 12)

        let full = ImportService.parseDate("03 Desember 2026")
        XCTAssertNotNil(full, "Full Indonesian month names should parse")
        XCTAssertEqual(TestSupport.ymd(full!).month, 12)
    }

    func testParseDateRejectsEmptyAndUnknownValues() {
        XCTAssertNil(ImportService.parseDate(""))
        XCTAssertNil(ImportService.parseDate("not-a-date"))
    }

    func testParseAmountHandlesRpIDRAndThousands() {
        XCTAssertEqual(ImportService.parseAmount("Rp45.000")!, 45_000, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("IDR 8.500.000")!, 8_500_000, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("286.000")!, 286_000, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("1.250.000,50")!, 1_250_000.50, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("286.000,50")!, 286_000.50, accuracy: 0.001)
    }

    func testParseAmountHandlesSignsAndDebitCreditMarkers() {
        XCTAssertEqual(ImportService.parseAmount("-45.000")!, -45_000, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("(286.000,50)")!, -286_000.50, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("286.000 DB")!, -286_000, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("45.000 DR")!, -45_000, accuracy: 0.001)
        XCTAssertEqual(ImportService.parseAmount("8.500.000 CR")!, 8_500_000, accuracy: 0.001)
    }

    func testSemicolonCSVFixtureMatchesExpectedRows() throws {
        let result = ImportService.importCSV(try TestSupport.fixtureData("indonesian-semicolon.csv"))
        XCTAssertTrue(result.errors.isEmpty, result.errors.joined(separator: "; "))
        XCTAssertEqual(result.rows.count, 3)

        XCTAssertEqual(result.rows[0].kind, .expense)
        XCTAssertEqual(result.rows[0].amount, 45_000, accuracy: 0.001)
        XCTAssertEqual(TestSupport.ymd(result.rows[0].date).day, 3)
        XCTAssertTrue(result.rows[0].rawDescription.contains("Demo Coffee Shop"))

        XCTAssertEqual(result.rows[1].kind, .income)
        XCTAssertEqual(result.rows[1].amount, 8_500_000, accuracy: 0.001)
        XCTAssertEqual(TestSupport.ymd(result.rows[1].date).day, 4)

        XCTAssertEqual(result.rows[2].kind, .expense)
        XCTAssertEqual(result.rows[2].amount, 286_000.50, accuracy: 0.001)
        XCTAssertEqual(TestSupport.ymd(result.rows[2].date).day, 5)
    }

    func testSampleStatementCSVMatchesExpectedTotals() throws {
        let result = ImportService.importCSV(try TestSupport.fixtureData("sample-statement.csv"))
        XCTAssertTrue(result.errors.isEmpty, result.errors.joined(separator: "; "))
        XCTAssertEqual(result.rows.count, 11)
        XCTAssertEqual(result.rows.filter { $0.kind == .income }.count, 1)
        XCTAssertEqual(result.rows.filter { $0.kind == .expense }.count, 10)

        let income = result.rows.filter { $0.kind == .income }.map(\.amount).reduce(0, +)
        let expenses = result.rows.filter { $0.kind == .expense }.map(\.amount).reduce(0, +)
        XCTAssertEqual(income, 8_500_000, accuracy: 0.001)
        XCTAssertEqual(expenses, 2_500_000 + 286_000 + 45_000 + 65_000 + 49_000 + 154_000 + 200_000 + 118_000 + 179_000 + 299_000, accuracy: 0.001)

        XCTAssertEqual(result.rows[0].kind, .income)
        XCTAssertEqual(result.rows[0].amount, 8_500_000, accuracy: 0.001)
        XCTAssertEqual(TestSupport.ymd(result.rows[0].date).day, 1)
        XCTAssertEqual(TestSupport.ymd(result.rows[0].date).month, 12)
        XCTAssertEqual(result.rows[1].rawDescription, "Demo Rent")
        XCTAssertEqual(result.rows[1].amount, 2_500_000, accuracy: 0.001)
    }

    func testCSVParserHonoursQuotedCommasAndIndonesianHeaders() {
        let csv = """
        Tanggal,Keterangan,Jumlah
        12/03/2026,"Demo Store, Jakarta",-45.000
        13/03/2026,Demo Salary,8.500.000
        """
        let result = ImportService.importCSV(Data(csv.utf8))
        XCTAssertTrue(result.errors.isEmpty, result.errors.joined(separator: "; "))
        XCTAssertEqual(result.rows.count, 2)
        XCTAssertEqual(result.rows[0].rawDescription, "Demo Store, Jakarta")
        XCTAssertEqual(result.rows[0].kind, .expense)
        XCTAssertEqual(result.rows[0].amount, 45_000, accuracy: 0.001)
        XCTAssertEqual(TestSupport.ymd(result.rows[0].date).day, 12)
        XCTAssertEqual(TestSupport.ymd(result.rows[0].date).month, 3)
        XCTAssertEqual(result.rows[1].kind, .income)
    }

    func testCSVReportsMissingHeadersAndBadRows() {
        let missing = ImportService.importCSV(Data("Foo,Bar\n1,2".utf8))
        XCTAssertTrue(missing.rows.isEmpty)
        XCTAssertFalse(missing.errors.isEmpty)

        let badDate = ImportService.importCSV(Data("Tanggal,Keterangan,Jumlah\nnope,Demo,-1000".utf8))
        XCTAssertTrue(badDate.rows.isEmpty)
        XCTAssertTrue(badDate.errors.contains { $0.contains("unrecognised date") })
    }

    func testPDFFixtureLinesParseAsThreeExpenses() throws {
        let lines = try TestSupport.fixtureText("indonesian-pdf-lines.txt")
        let pdf = TestSupport.makePDF(from: lines)
        let result = ImportService.importPDF(pdf)
        XCTAssertTrue(result.errors.isEmpty, result.errors.joined(separator: "; "))
        XCTAssertEqual(result.rows.count, 3, "PDF fixture should yield 3 transactions")
        XCTAssertEqual(result.rows.map(\.kind), [.expense, .expense, .expense])
        XCTAssertEqual(result.rows.map(\.amount), [45_000, 65_000, 286_000])
        XCTAssertEqual(TestSupport.ymd(result.rows[0].date).day, 3)
        XCTAssertEqual(TestSupport.ymd(result.rows[1].date).day, 4)
        XCTAssertEqual(TestSupport.ymd(result.rows[2].date).day, 5)
    }

    func testPDFCreditMarkerIsIncome() {
        let pdf = TestSupport.makePDF(from: "01/12/2026 Demo Salary 8.500.000 CR")
        let result = ImportService.importPDF(pdf)
        XCTAssertEqual(result.rows.count, 1)
        XCTAssertEqual(result.rows[0].kind, .income)
        XCTAssertEqual(result.rows[0].amount, 8_500_000, accuracy: 0.001)
    }
}
