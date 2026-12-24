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
