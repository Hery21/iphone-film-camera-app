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

    /// The lamp in the test picture is square: if it is not on the screen, the preview is stretched.
    private func assertLampIsSquare(line: UInt = #line) throws {
        let image = try XCTUnwrap(app.screenshot().image.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var columns = Set<Int>(), rows = Set<Int>()
        // The left part of the upper half, below the white lettering of the keys: nothing else there is pure white.
        for y in height * 10 / 100..<height / 2 {
            for x in 0..<width * 2 / 5 where pixels[(y * width + x) * 4..<(y * width + x) * 4 + 3].allSatisfy({ $0 > 250 }) {
                columns.insert(x)
                rows.insert(y)
            }
        }
        XCTAssertGreaterThan(columns.count, 20, line: line)
        XCTAssertEqual(Double(columns.count) / Double(rows.count), 1, accuracy: 0.05, line: line)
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

        app.buttons["Film"].tap()
        let look = app.cells["Warm 400"]
        let drawer = app.collectionViews.firstMatch
        for _ in 0..<5 where !look.isHittable { drawer.swipeDown() }
        XCTAssertTrue(look.waitForExistence(timeout: 5))
        // Each cartridge shows the scene in its film.
        expectation(for: NSPredicate(format: "value == 'with preview'"), evaluatedWith: look)
        waitForExpectations(timeout: 30)
        try screenshot("2-films")
        look.tap()
        XCTAssertEqual(app.buttons["Film"].value as? String, "Warm 400")

        app.buttons["Take photo"].tap()
        allowSaving()
        XCTAssertTrue(app.buttons["Keep"].waitForExistence(timeout: 15))
        sleep(1)
        try screenshot("25-developing")
        app.buttons["Keep"].tap()
        let thumbnail = app.buttons["Last photo"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: thumbnail)
        waitForExpectations(timeout: 15)
        thumbnail.tap()

        let position = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1 / '")).firstMatch
        XCTAssertTrue(position.waitForExistence(timeout: 10))
        sleep(3)
        try screenshot("3-review")
        app.buttons["Save copy"].tap()
        XCTAssertTrue(app.staticTexts["Saved to Photos"].waitForExistence(timeout: 10))
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Take photo"].waitForExistence(timeout: 5))
    }

    func testLessonFromReadingToAnswer() throws {
        XCTAssertTrue(app.buttons["Learn"].waitForExistence(timeout: 10))
        app.buttons["Learn"].tap()
        let lesson = app.staticTexts["6  Freeze"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 5))
        try screenshot("6-lessons")
        lesson.tap()
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 5))
        sleep(1)
        try screenshot("7-lesson")
        app.buttons["Try it"].tap()

        let task = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1/1'")).firstMatch
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        // Neither the task nor the controls lie on the picture.
        let picture = app.descendants(matching: .any)["Viewfinder"].firstMatch
        XCTAssertFalse(picture.frame.intersects(task.frame))
        XCTAssertFalse(picture.frame.intersects(app.buttons["Timer"].frame))
        XCTAssertTrue(app.buttons["Shutter mode"].isSelected)
        XCTAssertEqual(app.buttons["Shutter"].value as? String, "1/500")
        sleep(1)
        try screenshot("8-task")
        app.buttons["Take photo"].tap()
        allowSaving()

        XCTAssertTrue(app.buttons["Show the answer"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.images["Photo 1"].waitForExistence(timeout: 10))
        app.buttons["Show the answer"].tap()
        try screenshot("9-answer")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Take photo"].waitForExistence(timeout: 5))
        XCTAssertFalse(task.exists)
    }

    func testFieldGuideSetsUpTheCamera() throws {
        XCTAssertTrue(app.buttons["Learn"].waitForExistence(timeout: 10))
        app.buttons["Learn"].tap()
        app.buttons["Guide"].tap()
        let situation = app.staticTexts["Concert"]
        XCTAssertTrue(situation.waitForExistence(timeout: 5))
        try screenshot("91-guide")
        situation.tap()
        app.buttons["Set up camera"].tap()
        XCTAssertTrue(app.buttons["Shutter mode"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["Shutter"].value as? String, "1/125")
        // The film is back on the body once Adjust is closed.
        app.buttons["Done"].tap()
        XCTAssertEqual(app.buttons["Film"].value as? String, "Cine 500T")
    }

    func testEffectsAreAnimated() throws {
        XCTAssertTrue(app.buttons["Learn"].waitForExistence(timeout: 10))
        app.buttons["Learn"].tap()
        app.buttons["Effects"].tap()
        let shutter = app.staticTexts["Shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        try screenshot("92-effects")
        shutter.tap()
        let demo = app.descendants(matching: .any)["Animated example"].firstMatch
        XCTAssertTrue(demo.waitForExistence(timeout: 5))
        let first = demo.value as? String
        expectation(for: NSPredicate(format: "value != %@", first ?? ""), evaluatedWith: demo)
        waitForExpectations(timeout: 10)

        demo.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: demo.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)))
        XCTAssertEqual(demo.value as? String, "12 of 12")
        try screenshot("93-effect")
    }

    func testAdjustModesAndShape() throws {
        let adjust = app.buttons["Adjust"]
        XCTAssertTrue(adjust.waitForExistence(timeout: 10))
        let picture = app.descendants(matching: .any)["Viewfinder"].firstMatch
        let closed = picture.frame
        adjust.tap()
        // Opening the controls does not take from the picture.
        XCTAssertEqual(picture.frame, closed)
        let shutter = app.buttons["Shutter"]
        expectation(for: NSPredicate(format: "value == '1/125'"), evaluatedWith: shutter)
        waitForExpectations(timeout: 5)
        app.buttons["Shutter mode"].tap()

        let ruler = app.descendants(matching: .any)["Ruler"].firstMatch
        ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        XCTAssertNotEqual(shutter.value as? String, "1/125")
        try screenshot("4-adjust")

        // One tap back, whatever the mode.
        app.buttons["Manual mode"].tap()
        app.buttons["AUTO mode"].tap()
        XCTAssertTrue(app.buttons["AUTO mode"].isSelected)

        app.buttons["Grid"].tap()
        app.buttons["Shape 4:3"].tap()
        XCTAssertTrue(app.buttons["Shape 1:1"].exists)
        app.buttons["Done"].tap()
        XCTAssertFalse(ruler.exists)
        sleep(1)
        try screenshot("5-square-grid")
        try assertLampIsSquare()
    }
}
