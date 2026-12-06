import XCTest
@testable import FilmCamCore

final class ExposureMathTests: XCTestCase {

    func testSliderEndpointsMapToRange() {
        XCTAssertEqual(ExposureMath.logValue(slider: 0, lo: 32, hi: 2000), 32, accuracy: 1e-9)
        XCTAssertEqual(ExposureMath.logValue(slider: 1, lo: 32, hi: 2000), 2000, accuracy: 1e-6)
    }

    func testSliderIsClampedOutsideZeroToOne() {
        XCTAssertEqual(ExposureMath.logValue(slider: -5, lo: 32, hi: 2000), 32, accuracy: 1e-9)
        XCTAssertEqual(ExposureMath.logValue(slider: 9, lo: 32, hi: 2000), 2000, accuracy: 1e-6)
    }

    func testLogRoundTrip() {
        for t in stride(from: 0.0, through: 1.0, by: 0.1) {
            let v = ExposureMath.logValue(slider: t, lo: 1.0 / 8000, hi: 1.0 / 3)
            let back = ExposureMath.logSlider(value: v, lo: 1.0 / 8000, hi: 1.0 / 3)
            XCTAssertEqual(back, t, accuracy: 1e-9)
        }
    }

    func testInvalidRangeReturnsLowerBound() {
        XCTAssertEqual(ExposureMath.logValue(slider: 0.5, lo: 0, hi: 10), 0)
        XCTAssertEqual(ExposureMath.logValue(slider: 0.5, lo: 10, hi: 5), 10)
    }

    func testShutterLabels() {
        XCTAssertEqual(ExposureMath.shutterLabel(1.0 / 250), "1/250")
        XCTAssertEqual(ExposureMath.shutterLabel(1.0 / 8000), "1/8000")
        XCTAssertEqual(ExposureMath.shutterLabel(0.5), "0.5s")
        XCTAssertEqual(ExposureMath.shutterLabel(2), "2.0s")
        XCTAssertEqual(ExposureMath.shutterLabel(0), "-")
    }
}
