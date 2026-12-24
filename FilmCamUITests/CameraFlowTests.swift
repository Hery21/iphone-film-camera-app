import XCTest

/// Runs in the simulator with `SimulatedCamera`.
final class CameraFlowTests: XCTestCase {

    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        app.launch()
    }

    /// Also saved to the folder in `SCREENSHOTS`, for CI.
    private func screenshot(_ name: String) throws {
        let png = app.screenshot().pngRepresentation
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOTS"] else { return }
        try png.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    /// Answers the photo library question, if iOS asks it.
    private func allowSaving() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow' OR label == 'OK'"))
        if allow.firstMatch.waitForExistence(timeout: 5) { allow.firstMatch.tap() }
    }

    func testShootWithALookThenReviewIt() throws {
        XCTAssertTrue(app.buttons["Take photo"].waitForExistence(timeout: 10))
        try screenshot("1-camera")

        app.buttons["Original"].firstMatch.tap()
        let look = app.cells["Warm 400"]
        XCTAssertTrue(look.waitForExistence(timeout: 5))
        sleep(2)
        try screenshot("2-looks")
        look.tap()
        XCTAssertTrue(app.buttons["Warm 400"].exists)
        try screenshot("3-warm-400")

        app.buttons["Take photo"].tap()
        allowSaving()
        let thumbnail = app.buttons["Last photo"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: thumbnail)
        waitForExpectations(timeout: 15)
        thumbnail.tap()

        XCTAssertTrue(app.staticTexts["1 / 1"].waitForExistence(timeout: 10))
        sleep(2)
        try screenshot("4-review")
        app.buttons["SAVE COPY"].tap()
        XCTAssertTrue(app.staticTexts["Saved to Photos"].waitForExistence(timeout: 10))
        app.buttons["CLOSE"].tap()
        XCTAssertTrue(app.buttons["Take photo"].waitForExistence(timeout: 5))
    }

    func testProControlsAndOptions() throws {
        XCTAssertTrue(app.buttons["PRO"].waitForExistence(timeout: 10))
        app.buttons["PRO"].tap()
        XCTAssertTrue(app.staticTexts["1/125"].waitForExistence(timeout: 5))
        app.sliders["SHUTTER"].adjust(toNormalizedSliderPosition: 0.9)
        XCTAssertFalse(app.staticTexts["1/125"].exists)
        app.buttons["GRID"].tap()
        app.buttons["4:3"].tap()
        XCTAssertTrue(app.buttons["1:1"].exists)
        try screenshot("5-pro-square-grid")
        app.buttons["AUTO"].tap()
        XCTAssertTrue(app.staticTexts["1/125"].waitForExistence(timeout: 5))
    }
}
