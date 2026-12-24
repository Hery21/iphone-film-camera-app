import XCTest
@testable import FilmCamCore

final class PreviewBudgetTests: XCTestCase {

    func testStartsWithAllEffects() {
        XCTAssertFalse(PreviewBudget().isLite)
    }

    func testOneSlowFrameIsForgiven() {
        var budget = PreviewBudget()
        for i in 0..<100 { budget.record(seconds: i % 5 == 0 ? 0.2 : 0.01) }
        XCTAssertFalse(budget.isLite)
    }

    func testSustainedSlowFramesDropTheCostlyEffectsForGood() {
        var budget = PreviewBudget()
        for _ in 0..<15 { budget.record(seconds: 0.08) }
        XCTAssertTrue(budget.isLite)
        for _ in 0..<100 { budget.record(seconds: 0.01) }
        XCTAssertTrue(budget.isLite, "switching back and forth would flicker")
    }
}
