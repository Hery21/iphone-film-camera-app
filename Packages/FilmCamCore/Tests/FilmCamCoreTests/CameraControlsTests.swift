import XCTest
@testable import FilmCamCore

final class CameraControlsTests: XCTestCase {

    private let metered = Exposure(seconds: 1.0 / 100, iso: 200)
    private let limits = ExposureLimits(iso: 32...1600, shutter: 1.0 / 8000...1.0 / 3)

    private func controls(_ mode: CameraControls.Mode) -> CameraControls {
        var controls = CameraControls()
        controls.select(mode, metered: metered)
        return controls
    }

    // MARK: Modes

    func testStartsAutomaticOnBrightness() {
        let controls = CameraControls()
        XCTAssertEqual(controls.mode, .auto)
        XCTAssertEqual(controls.selected, .brightness)
        XCTAssertEqual(controls.manual, ManualControls())
    }

    func testAModeFixesWhatItNamesAtTheCurrentExposure() {
        XCTAssertEqual(controls(.shutter).manual, ManualControls(shutter: 1.0 / 100))
        XCTAssertEqual(controls(.shutter).selected, .shutter)
        XCTAssertEqual(controls(.iso).manual, ManualControls(iso: 200))
        XCTAssertEqual(controls(.iso).selected, .iso)
        XCTAssertEqual(controls(.manual).manual, ManualControls(shutter: 1.0 / 100, iso: 200))
        XCTAssertEqual(controls(.manual).selected, .shutter)
    }

    func testAnyModeIsOneStepAway() {
        var controls = self.controls(.manual)
        controls.select(.auto, metered: metered)
        XCTAssertEqual(controls, CameraControls())
    }

    func testAutoMakesEverythingAutomatic() {
        for mode in CameraControls.Mode.allCases {
            var controls = self.controls(mode)
            controls.bias = 1
            controls.select(.whiteBalance)
            controls.select(.focus)
            controls.select(.auto, metered: metered)
            XCTAssertEqual(controls, CameraControls(), "from \(mode)")
        }
    }

    func testAutomaticExposureLeavesWhiteBalanceAndFocusAlone() {
        var controls = self.controls(.shutter)
        controls.select(.whiteBalance)
        controls.select(.shutter)
        controls.reset(metered: metered)
        XCTAssertEqual(controls.mode, .auto)
        XCTAssertEqual(controls.manual, ManualControls(kelvin: 5500))
    }

    func testChoosingTheCurrentModeAgainKeepsItsValue() {
        var controls = self.controls(.shutter)
        controls.adjust(by: 0.1, metered: metered, limits: limits)
        let shutter = controls.manual.shutter
        controls.select(.shutter, metered: metered)
        XCTAssertEqual(controls.manual.shutter, shutter)
    }

    func testModesLeaveWhiteBalanceAndFocusAlone() {
        var controls = CameraControls()
        controls.select(.focus)
        controls.select(.shutter, metered: metered)
        XCTAssertNotNil(controls.manual.focus)
    }

    func testFullyManualHasNoBrightnessCorrection() {
        var controls = CameraControls()
        controls.bias = 1
        controls.select(.manual, metered: metered)
        XCTAssertEqual(controls.bias, 0)
        controls.bias = 1
        XCTAssertEqual(controls.bias, 0)
    }

    // MARK: Display

    func testSelectingWhiteBalanceSetsItByHand() {
        var controls = CameraControls()
        controls.select(.whiteBalance)
        XCTAssertEqual(controls.selected, .whiteBalance)
        XCTAssertEqual(controls.manual.kelvin, 5500)
    }

    func testReturningToASettingKeepsItsValue() {
        var controls = CameraControls()
        controls.select(.focus)
        controls.adjust(by: 0.1, metered: metered, limits: limits)
        let focus = controls.manual.focus
        controls.select(.brightness)
        controls.select(.focus)
        XCTAssertEqual(controls.manual.focus, focus)
    }

    func testAutomaticValuesCannotBeSelected() {
        var controls = CameraControls()
        controls.select(.shutter)
        XCTAssertEqual(controls.selected, .brightness)
        controls = self.controls(.manual)
        controls.select(.iso)
        XCTAssertEqual(controls.selected, .iso)
        controls.select(.brightness)
        XCTAssertEqual(controls.selected, .iso, "nothing to correct when all is manual")
    }

    // MARK: Ruler

    func testResetMakesTheSelectedSettingAutomaticAgain() {
        var controls = self.controls(.iso)
        controls.select(.whiteBalance)
        controls.reset(metered: metered)
        XCTAssertNil(controls.manual.kelvin)
        XCTAssertEqual(controls.selected, .iso, "back to what the mode says")
        controls.reset(metered: metered)
        XCTAssertEqual(controls.mode, .auto, "an automatic ISO means the AUTO mode")
    }

    func testResetOfBrightnessIsNoCorrection() {
        var controls = CameraControls()
        controls.bias = 1.5
        controls.reset(metered: metered)
        XCTAssertEqual(controls.bias, 0)
    }

    func testPositionSaysWhereTheValueStandsOnTheRuler() {
        var controls = CameraControls()
        XCTAssertEqual(controls.position(metered: metered, limits: limits), 0.5, accuracy: 1e-9)
        controls.adjust(by: 1, metered: metered, limits: limits)
        XCTAssertEqual(controls.position(metered: metered, limits: limits), 1, accuracy: 1e-9)
        controls.select(.manual, metered: metered)
        controls.select(.iso)
        controls.adjust(by: -1, metered: metered, limits: limits)
        XCTAssertEqual(controls.position(metered: metered, limits: limits), 0, accuracy: 1e-9)
    }

    func testRulerTurnsBrightnessWithinTwoStops() {
        var controls = CameraControls()
        controls.adjust(by: 0.25, metered: metered, limits: limits)
        XCTAssertEqual(controls.bias, 1, accuracy: 1e-5)
        controls.adjust(by: 5, metered: metered, limits: limits)
        XCTAssertEqual(controls.bias, 2)
    }

    func testRulerCoversTheWholeRangeOfTheHardware() {
        var controls = self.controls(.manual)
        controls.adjust(by: 1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.shutter!, 1.0 / 3, accuracy: 1e-9)
        controls.select(.iso)
        controls.adjust(by: -1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.iso!, 32, accuracy: 1e-9)
    }

    func testRulerTurnsWhiteBalanceAndFocus() {
        var controls = CameraControls()
        controls.select(.whiteBalance)
        controls.adjust(by: 1, metered: metered, limits: limits)
        XCTAssertEqual(controls.manual.kelvin, 10000)
        controls.select(.focus)
        controls.adjust(by: -1, metered: metered, limits: limits)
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
