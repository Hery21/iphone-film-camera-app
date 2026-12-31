import XCTest
@testable import FilmCamCore

final class CameraControlsTests: XCTestCase {

    private let metered = Reading(exposure: Exposure(seconds: 1.0 / 100, iso: 200), kelvin: 4000, focus: 0.3)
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
        controls.adjust(by: 0.1, metered: metered, limits: limits)
        let kelvin = controls.manual.kelvin
        controls.select(.shutter)
        controls.reset()
        XCTAssertEqual(controls.mode, .auto)
        XCTAssertEqual(controls.manual, ManualControls(kelvin: kelvin))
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
        controls.adjust(by: 0.1, metered: metered, limits: limits)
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

    /// A tap only says what the ruler is for. The camera goes on by itself until the ruler moves.
    func testATapChangesNothing() {
        for setting in CameraControls.Setting.allCases {
            var controls = CameraControls()
            controls.select(setting)
            XCTAssertEqual(controls.selected, setting)
            XCTAssertEqual(controls.manual, ManualControls(), "\(setting)")
            XCTAssertEqual(controls.mode, .auto)
        }
    }

    func testTheRulerStartsWhereTheCameraIs() {
        for setting in CameraControls.Setting.allCases {
            var controls = CameraControls()
            controls.select(setting)
            controls.adjust(by: 0, metered: metered, limits: limits)
            switch setting {
            case .shutter: XCTAssertEqual(controls.manual.shutter!, 1.0 / 100, accuracy: 1e-6)
            case .iso: XCTAssertEqual(controls.manual.iso!, 200, accuracy: 1e-6)
            case .brightness: XCTAssertEqual(controls.bias, 0, accuracy: 1e-6)
            case .whiteBalance: XCTAssertEqual(controls.manual.kelvin!, 4000, accuracy: 0.1)
            case .focus: XCTAssertEqual(controls.manual.focus!, 0.3, accuracy: 1e-6)
            }
        }
    }

    func testTheRulerChoosesTheModeThatTheSettingNeeds() {
        func after(_ mode: CameraControls.Mode, _ setting: CameraControls.Setting) -> CameraControls {
            var controls = self.controls(mode)
            controls.select(setting)
            controls.adjust(by: 0.1, metered: metered, limits: limits)
            return controls
        }
        XCTAssertEqual(after(.auto, .shutter).mode, .shutter)
        XCTAssertEqual(after(.auto, .iso).mode, .iso)
        XCTAssertEqual(after(.shutter, .iso).mode, .manual, "both by hand now")
        XCTAssertEqual(after(.shutter, .iso).manual.shutter, 1.0 / 100)
        XCTAssertEqual(after(.iso, .shutter).mode, .manual)
        XCTAssertEqual(after(.manual, .iso).mode, .manual)
        XCTAssertEqual(after(.shutter, .whiteBalance).mode, .shutter)
    }

    func testGoingManualByRulerDropsTheBrightnessCorrection() {
        var controls = self.controls(.shutter)
        controls.bias = 1
        controls.select(.iso)
        controls.adjust(by: 0.1, metered: metered, limits: limits)
        XCTAssertEqual(controls.bias, 0)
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

    func testManualHasNothingToCorrect() {
        var controls = self.controls(.manual)
        controls.select(.brightness)
        XCTAssertEqual(controls.selected, .shutter)
    }

    // MARK: Ruler

    func testResetMakesOnlyTheSelectedSettingAutomatic() {
        var controls = self.controls(.manual)
        controls.select(.whiteBalance)
        controls.adjust(by: 0.1, metered: metered, limits: limits)
        controls.reset()
        XCTAssertNil(controls.manual.kelvin)
        XCTAssertEqual(controls.mode, .manual)
        controls.select(.shutter)
        controls.reset()
        XCTAssertEqual(controls.mode, .iso)
        XCTAssertEqual(controls.manual, ManualControls(iso: 200))
        controls.select(.iso)
        controls.reset()
        XCTAssertEqual(controls, { var all = CameraControls(); all.select(.iso); return all }())
    }

    func testResetOfBrightnessIsNoCorrection() {
        var controls = CameraControls()
        controls.bias = 1.5
        controls.reset()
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
