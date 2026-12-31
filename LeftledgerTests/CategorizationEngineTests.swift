import XCTest
@testable import Leftledger

final class CategorizationEngineTests: XCTestCase {

    func testNormalizeMerchantStripsProcessorPrefixesAndReferenceNumbers() {
        XCTAssertEqual(CategorizationEngine.normalizeMerchant("SQ *BLUE BOTTLE"), "Blue Bottle")
        XCTAssertEqual(CategorizationEngine.normalizeMerchant("WHOLE FOODS 10234"), "Whole Foods")
        XCTAssertEqual(CategorizationEngine.normalizeMerchant("Demo Coffee Shop"), "Demo Coffee Shop")
    }

    func testKeywordRulesCategoriseCommonMerchants() {
        let grocery = CategorizationEngine.categorize(
            merchant: "Demo Grocery Store", rawDescription: "Demo Grocery Store", learned: [], kind: .expense
        )
        XCTAssertEqual(grocery.category, .groceries)

        let dining = CategorizationEngine.categorize(
            merchant: "Starbucks", rawDescription: "STARBUCKS 123", learned: [], kind: .expense
        )
        XCTAssertEqual(dining.category, .dining)

        let streaming = CategorizationEngine.categorize(
            merchant: "Netflix", rawDescription: "NETFLIX.COM", learned: [], kind: .expense
        )
        XCTAssertEqual(streaming.category, .subscriptions)
    }

    func testIncomeDoesNotReceiveExpenseCategories() {
        let salary = CategorizationEngine.categorize(
            merchant: "Demo Salary", rawDescription: "Demo Salary payroll", learned: [], kind: .income
        )
        XCTAssertEqual(salary.category, .salary)

        let unknownIncome = CategorizationEngine.categorize(
            merchant: "Demo Coffee Shop", rawDescription: "Demo Coffee Shop", learned: [], kind: .income
        )
        XCTAssertEqual(unknownIncome.category, .otherIncome)
        XCTAssertTrue(unknownIncome.category.isIncome)
    }

    func testUnknownExpenseStaysUncategorized() {
        let result = CategorizationEngine.categorize(
            merchant: "Demo Market", rawDescription: "Demo Market", learned: [], kind: .expense
        )
        XCTAssertEqual(result.category, .uncategorized)
        XCTAssertLessThan(result.confidence, 0.5)
    }

    func testLearnedRuleTakesPrecedenceOverKeywords() {
        let rule = MerchantRule(normalizedMerchant: "starbucks", category: .groceries)
        let result = CategorizationEngine.categorize(
            merchant: "Starbucks", rawDescription: "STARBUCKS", learned: [rule], kind: .expense
        )
        XCTAssertEqual(result.category, .groceries)
        XCTAssertTrue(result.learnedRuleUsed)
        XCTAssertEqual(result.confidence, 0.98, accuracy: 0.001)
    }
}
