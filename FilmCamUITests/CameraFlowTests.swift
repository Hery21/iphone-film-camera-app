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

        app.buttons["Change film"].tap()
        let look = app.cells["Warm 400"]
        XCTAssertTrue(look.waitForExistence(timeout: 5))
        look.tap()
        XCTAssertEqual(app.buttons["Change film"].value as? String, "Warm 400")
        try screenshot("2-film")
        app.buttons["CLOSE"].tap()

        app.buttons["Take photo"].tap()
        allowSaving()
        let thumbnail = app.buttons["Last photo"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: thumbnail)
        waitForExpectations(timeout: 15)
        thumbnail.tap()

        XCTAssertTrue(app.staticTexts["1 / 1"].waitForExistence(timeout: 10))
        sleep(2)
        try screenshot("3-review")
        app.buttons["SAVE COPY"].tap()
        XCTAssertTrue(app.staticTexts["Saved to Photos"].waitForExistence(timeout: 10))
        app.buttons["CLOSE"].tap()
        XCTAssertTrue(app.buttons["Take photo"].waitForExistence(timeout: 5))
    }

    func testDialWheelAndKeys() throws {
        let shutter = app.buttons["Shutter"]
        XCTAssertTrue(app.buttons["Mode dial"].waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "value == '1/125'"), evaluatedWith: shutter)
        waitForExpectations(timeout: 5)
        app.buttons["Mode dial"].tap()
        XCTAssertEqual(app.buttons["Mode dial"].value as? String, "Shutter")

        let wheel = app.descendants(matching: .any)["Control wheel"].firstMatch
        wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)))
        XCTAssertNotEqual(shutter.value as? String, "1/125")

        app.buttons["GRID"].tap()
        app.buttons["SHAPE"].tap()
        XCTAssertTrue(app.staticTexts["1:1"].exists)
        try screenshot("4-shutter-square-grid")
        app.buttons["FULL"].tap()
        sleep(1)
        try screenshot("5-full")
        app.buttons["BODY"].tap()
        XCTAssertFalse(app.buttons["BODY"].exists)
    }
}
