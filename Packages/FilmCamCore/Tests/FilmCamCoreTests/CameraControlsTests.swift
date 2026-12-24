import XCTest
@testable import FilmCamCore

final class CameraControlsTests: XCTestCase {

    private let metered = Exposure(seconds: 1.0 / 100, iso: 200)
    private let limits = ExposureLimits(iso: 32...1600, shutter: 1.0 / 8000...1.0 / 3)

    private func controls(_ mode: CameraControls.Mode) -> CameraControls {
        var controls = CameraControls()
        while controls.mode != mode { controls.turnDial(metered: metered) }
        return controls
    }

    // MARK: Dial

    func testStartsAutomaticWithTheWheelOnBrightness() {
        let controls = CameraControls()
        XCTAssertEqual(controls.mode, .auto)
        XCTAssertEqual(controls.selected, .brightness)
        XCTAssertEqual(controls.manual, ManualControls())
    }

    func testDialFixesWhatItNamesAtTheCurrentExposure() {
        XCTAssertEqual(controls(.shutter).manual, ManualControls(shutter: 1.0 / 100))
        XCTAssertEqual(controls(.shutter).selected, .shutter)
        XCTAssertEqual(controls(.iso).manual, ManualControls(iso: 200))
        XCTAssertEqual(controls(.iso).selected, .iso)
        XCTAssertEqual(controls(.manual).manual, ManualControls(shutter: 1.0 / 100, iso: 200))
        XCTAssertEqual(controls(.manual).selected, .shutter)
    }

    func testDialGoesRoundToAutomatic() {
        var controls = self.controls(.manual)
        controls.turnDial(metered: metered)
        XCTAssertEqual(controls, CameraControls())
    }

    func testDialLeavesWhiteBalanceAndFocusAlone() {
        var controls = CameraControls()
        controls.tap(.focus)
        controls.turnDial(metered: metered)
        XCTAssertNotNil(controls.manual.focus)
    }

    func testFullyManualHasNoBrightnessCorrection() {
        var controls = CameraControls()
        controls.bias = 1
        while controls.mode != .manual { controls.turnDial(metered: metered) }
        XCTAssertEqual(controls.bias, 0)
        controls.bias = 1
        XCTAssertEqual(controls.bias, 0)
    }

    // MARK: Display

    func testTappingWhiteBalanceSetsItByHandAndTappingAgainFreesIt() {
        var controls = self.controls(.iso)
        controls.tap(.whiteBalance)
        XCTAssertEqual(controls.selected, .whiteBalance)
        XCTAssertEqual(controls.manual.kelvin, 5500)
        controls.tap(.whiteBalance)
        XCTAssertNil(controls.manual.kelvin)
        XCTAssertEqual(controls.selected, .iso, "back to what the dial says")
    }

    func testReturningToASettingKeepsItsValue() {
        var controls = CameraControls()
        controls.tap(.focus)
        controls.turnWheel(by: 0.1, metered: metered, limits: limits)
        let focus = controls.manual.focus
        controls.tap(.brightness)
        controls.tap(.focus)
        XCTAssertEqual(controls.manual.focus, focus)
    }

    func testAutomaticValuesCannotBeSelected() {
        var controls = CameraControls()
        controls.tap(.shutter)
        XCTAssertEqual(controls.selected, .brightness)
        controls = self.controls(.manual)
        controls.tap(.iso)
        XCTAssertEqual(controls.selected, .iso)
        controls.tap(.brightness)
        XCTAssertEqual(controls.selected, .iso, "nothing to correct when all is manual")
    }

    // MARK: Wheel

    func testWheelTurnsBrightnessWithinTwoStops() {
        var controls = CameraControls()
        controls.turnWheel(by: 0.25, metered: metered, limits: limits)
        XCTAssertEqual(controls.bias, 1, accuracy: 1e-5)
        controls.turnWheel(by: 5, metered: metered, limits: limits)
        XCTAssertEqual(controls.bias, 2)
    }

    func testWheelCoversTheWholeRangeOfTheHardware() {
        var controls = self.controls(.manual)
        controls.turnWheel(by: 1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.shutter!, 1.0 / 3, accuracy: 1e-9)
        controls.tap(.iso)
        controls.turnWheel(by: -1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.iso!, 32, accuracy: 1e-9)
    }

    func testWheelTurnsWhiteBalanceAndFocus() {
        var controls = CameraControls()
        controls.tap(.whiteBalance)
        controls.turnWheel(by: 1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.kelvin, 10000)
        controls.tap(.focus)
        controls.turnWheel(by: -1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.focus, 0)
    }

    // MARK: Meter and level

    func testMeterPointsAtTheError() {
        XCTAssertEqual(ExposureControl.meter(0), "-··▼··+")
        XCTAssertEqual(ExposureControl.meter(1), "-··0▼·+")
        XCTAssertEqual(ExposureControl.meter(-9), "▼··0··+")
        XCTAssertEqual(ExposureControl.meter(.nan), "-··0··+")
    }

    func testTiltIsMeasuredFromTheNearestSide() {
        func gravity(_ degrees: Double) -> (Double, Double) {
            return (sin(degrees * .pi / 180), -cos(degrees * .pi / 180))
        }
        for side in [0.0, 90, 180, 270] {
            let (x, y) = gravity(side + 5)
            XCTAssertEqual(CaptureOrientation.tilt(x: x, y: y)!, 5, accuracy: 1e-6)
            let (x2, y2) = gravity(side - 5)
            XCTAssertEqual(CaptureOrientation.tilt(x: x2, y: y2)!, -5, accuracy: 1e-6)
        }
        XCTAssertNil(CaptureOrientation.tilt(x: 0.1, y: -0.1), "lying flat there is no horizon")
    }
}
