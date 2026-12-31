import XCTest
@testable import FilmCamCore

final class PreviewBudgetTests: XCTestCase {

    private func budget(after frames: Int, seconds: Double) -> PreviewBudget {
        var budget = PreviewBudget()
        for _ in 0..<frames { budget.record(seconds: seconds) }
        return budget
    }

    func testStartsWithEverything() {
        XCTAssertEqual(PreviewBudget().detail, .full)
    }

    /// A frame that takes a little longer than 1/30 s makes the next one drop out: half the speed.
    func testAFrameThatMissesTheNextOneIsTooSlow() {
        XCTAssertEqual(budget(after: 15, seconds: 0.036).detail, .small)
        XCTAssertEqual(budget(after: 500, seconds: 0.025).detail, .full)
    }

    func testSavesPixelsFirstAndEffectsLast() {
        XCTAssertEqual(budget(after: 14, seconds: 0.05).detail, .full, "a hiccup is no reason")
        XCTAssertEqual(budget(after: 29, seconds: 0.05).detail, .small)
        XCTAssertEqual(budget(after: 30, seconds: 0.05).detail, .lite)
        XCTAssertEqual(budget(after: 500, seconds: 0.05).detail, .lite)
    }

    func testFastFramesMakeUpForSlowOnes() {
        var budget = PreviewBudget()
        for frame in 0..<200 { budget.record(seconds: frame % 2 == 0 ? 0.05 : 0.01) }
        XCTAssertEqual(budget.detail, .full)
    }
}
