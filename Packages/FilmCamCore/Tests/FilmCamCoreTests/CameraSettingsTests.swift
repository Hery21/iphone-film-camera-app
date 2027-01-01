import XCTest
@testable import FilmCamCore

final class CameraSettingsTests: XCTestCase {

    func testNextWalksThroughAllCasesAndWraps() {
        XCTAssertEqual(SelfTimer.off.next, .three)
        XCTAssertEqual(SelfTimer.ten.next, .off)
        XCTAssertEqual(FlashMode.on.next, .off)
        XCTAssertEqual(AspectRatio.fourThree.next, .square)
    }

    func testRoundTrip() {
        var settings = CameraSettings()
        settings.flash = .on
        settings.favorites = ["Mono 400"]
        XCTAssertEqual(CameraSettings(data: settings.data), settings)
    }

    func testMissingOrBrokenDataGivesDefaults() {
        XCTAssertEqual(CameraSettings(data: nil), CameraSettings())
        XCTAssertEqual(CameraSettings(data: Data("nonsense".utf8)), CameraSettings())
    }

    /// The phones' screens are 16:9: that picture fills them, and is what is saved.
    func testFullViewShowsThePictureThatFillsTheScreen() {
        var settings = CameraSettings()
        XCTAssertFalse(settings.isFullView)
        settings.toggleFullView()
        XCTAssertTrue(settings.isFullView)
        XCTAssertEqual(settings.aspect, .sixteenNine)
        XCTAssertEqual(CameraSettings(data: settings.data), settings)
        settings.toggleFullView()
        XCTAssertEqual(settings.aspect, .fourThree)
        settings.toggleFullView()
        settings.aspect = .square
        settings.toggleFullView()
        XCTAssertEqual(settings.aspect, .square, "chosen by the user")
    }

    /// An update of the app must not lose favourites.
    func testSettingsFromBeforeFullViewAreKept() throws {
        var old = CameraSettings()
        old.toggleFavorite("Gold 200")
        var json = try JSONSerialization.jsonObject(with: old.data!) as! [String: Any]
        json["fullView"] = nil
        let settings = CameraSettings(data: try JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(settings.favorites, ["Gold 200"])
        XCTAssertFalse(settings.isFullView)
    }

    func testUnknownLookFallsBackToOriginal() {
        var settings = CameraSettings()
        settings.lookName = "Deleted look"
        XCTAssertEqual(settings.look, .original)
    }

    func testFavoritesComeFirstInPresetOrder() {
        var settings = CameraSettings()
        settings.toggleFavorite("Mono 400")
        settings.toggleFavorite("Warm 400")
        let names = settings.orderedLooks.map { $0.name }
        XCTAssertEqual(Array(names.prefix(3)), ["Original", "Warm 400", "Mono 400"])
        XCTAssertEqual(names.count, FilmLookParams.presets.count)
        settings.toggleFavorite("Mono 400")
        XCTAssertEqual(settings.favorites, ["Warm 400"])
    }
}
