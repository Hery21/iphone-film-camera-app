import XCTest
@testable import FilmCamCore

final class RulerTests: XCTestCase {

    /// How far the value goes when the finger crosses `way` of the ruler within `seconds`, in 60 steps a second.
    private func drag(_ way: Double, in seconds: Double) -> Double {
        let steps = Int(seconds * 60)
        return (0..<steps).reduce(0) { sum, _ in sum + Ruler.amount(moved: way / Double(steps), seconds: 1.0 / 60) }
    }

    func testResistsTheFinger() {
        XCTAssertEqual(drag(0.2, in: 1), 0.06, accuracy: 0.005, "slow: fine steps")
        XCTAssertEqual(drag(0.8, in: 0.3), 0.8 * 0.75, accuracy: 0.01, "a swipe gets far, but less far than the finger")
    }

    func testFasterNeverMeansLess() {
        let gains = stride(from: 0.05, through: 4, by: 0.05).map { Ruler.amount(moved: $0 / 60, seconds: 1.0 / 60) / ($0 / 60) }
        for (slower, faster) in zip(gains, gains.dropFirst()) { XCTAssertGreaterThanOrEqual(faster, slower - 1e-9) }
        XCTAssertLessThan(gains.last!, 1)
    }

    func testBothWaysAlike() {
        XCTAssertEqual(Ruler.amount(moved: -0.01, seconds: 0.02), -Ruler.amount(moved: 0.01, seconds: 0.02))
    }

    func testNoTimeBetweenTouchesIsNoJump() {
        XCTAssertEqual(Ruler.amount(moved: 0.01, seconds: 0), 0.003, accuracy: 1e-9)
    }
}
