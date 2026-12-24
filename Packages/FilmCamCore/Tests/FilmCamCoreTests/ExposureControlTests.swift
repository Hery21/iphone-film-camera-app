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

    func testPriorityRaisesTheFreeValueWhenTooDark() {
        // Offset is metered minus target: negative means underexposed.
        XCTAssertGreaterThan(ExposureControl.adjusted(100, offset: -1, min: 32, max: 1600), 100)
        XCTAssertLessThan(ExposureControl.adjusted(100, offset: 1, min: 32, max: 1600), 100)
    }

    func testPriorityLeavesSmallErrorsAlone() {
        XCTAssertEqual(ExposureControl.adjusted(100, offset: 0.05, min: 32, max: 1600), 100)
    }

    func testPriorityConvergesWithoutOvershoot() {
        let correct = 800.0
        var iso = 50.0
        for _ in 0..<20 {
            iso = ExposureControl.adjusted(iso, offset: log2(iso / correct), min: 32, max: 1600)
            XCTAssertLessThanOrEqual(iso, correct)
        }
        XCTAssertEqual(log2(iso / correct), 0, accuracy: 0.1)
    }

    func testPriorityStaysInsideTheHardwareRange() {
        XCTAssertEqual(ExposureControl.adjusted(1600, offset: -3, min: 32, max: 1600), 1600)
    }

    func testPriorityIgnoresAMissingMeterReading() {
        XCTAssertEqual(ExposureControl.adjusted(100, offset: .nan, min: 32, max: 1600), 100)
    }

    func testFixingTheShutterMovesISOToKeepTheBrightness() {
        let e = ExposureControl.resolve(shutter: 1.0 / 200, iso: nil, metered: Exposure(seconds: 1.0 / 100, iso: 100))
        XCTAssertEqual(e.seconds, 1.0 / 200)
        XCTAssertEqual(e.iso, 200, accuracy: 1e-9)
    }

    func testFixingISOMovesTheShutterToKeepTheBrightness() {
        let e = ExposureControl.resolve(shutter: nil, iso: 400, metered: Exposure(seconds: 1.0 / 100, iso: 100))
        XCTAssertEqual(e.seconds, 1.0 / 400, accuracy: 1e-9)
        XCTAssertEqual(e.iso, 400)
    }

    func testFullyManualIgnoresTheMeter() {
        let e = ExposureControl.resolve(shutter: 0.1, iso: 50, metered: Exposure(seconds: 1, iso: 1000))
        XCTAssertEqual(e, Exposure(seconds: 0.1, iso: 50))
    }
}
