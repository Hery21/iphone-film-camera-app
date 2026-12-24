import XCTest
@testable import FilmCamCore

/// Accelerometer axes: x to the right of the screen, y to its top, in g.
final class CaptureOrientationTests: XCTestCase {

    func testFourWaysOfHoldingThePhone() {
        XCTAssertEqual(CaptureOrientation.portrait.updated(x: 0, y: -1), .portrait)
        XCTAssertEqual(CaptureOrientation.portrait.updated(x: 0, y: 1), .portraitUpsideDown)
        XCTAssertEqual(CaptureOrientation.portrait.updated(x: -1, y: 0), .homeRight)
        XCTAssertEqual(CaptureOrientation.portrait.updated(x: 1, y: 0), .homeLeft)
    }

    func testFlatPhoneKeepsTheLastOrientation() {
        XCTAssertEqual(CaptureOrientation.homeRight.updated(x: 0.1, y: -0.1), .homeRight)
    }

    func testDiagonalKeepsTheLastOrientation() {
        XCTAssertEqual(CaptureOrientation.portrait.updated(x: -0.7, y: -0.68), .portrait)
        XCTAssertEqual(CaptureOrientation.homeRight.updated(x: -0.68, y: -0.7), .homeRight)
    }
}
