import XCTest
@testable import FilmCamCore

final class ExposureControlTests: XCTestCase {

    func testDraggingUpBrightens() {
        XCTAssertEqual(ExposureControl.bias(start: 0, dragUp: 0.25), 1, accuracy: 1e-6)
    }

    func testBiasIsLimitedToTwoStops() {
        XCTAssertEqual(ExposureControl.bias(start: 1.5, dragUp: 1), 2)
        XCTAssertEqual(ExposureControl.bias(start: 0, dragUp: -3), -2)
    }

    func testBiasLabels() {
        XCTAssertEqual(ExposureControl.biasLabel(0.72), "+0.7 EV")
        XCTAssertEqual(ExposureControl.biasLabel(-1), "-1.0 EV")
        XCTAssertEqual(ExposureControl.biasLabel(-0.04), "0.0 EV")
    }
}
