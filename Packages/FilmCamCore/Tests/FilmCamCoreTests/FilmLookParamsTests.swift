import XCTest
@testable import FilmCamCore

final class FilmLookParamsTests: XCTestCase {

    func testOriginalIsNeutral() {
        XCTAssertTrue(FilmLookParams.original.isNeutral)
    }

    func testOtherPresetsAreNotNeutral() {
        for preset in FilmLookParams.presets where preset.name != "Original" {
            XCTAssertFalse(preset.isNeutral, preset.name)
        }
    }

    func testPresetNamesAreUnique() {
        let names = FilmLookParams.presets.map { $0.name }
        XCTAssertEqual(Set(names).count, names.count)
    }

    func testPresetValuesAreInRange() {
        for p in FilmLookParams.presets {
            XCTAssertTrue((0...1).contains(p.fade), p.name)
            XCTAssertTrue((0...1).contains(p.grain), p.name)
            XCTAssertTrue((0...1).contains(p.vignette), p.name)
            XCTAssertTrue((-1...1).contains(p.warmth), p.name)
            XCTAssertTrue((0...2).contains(p.saturation), p.name)
        }
    }

    func testCodableRoundTrip() throws {
        let data = try JSONEncoder().encode(FilmLookParams.presets)
        let back = try JSONDecoder().decode([FilmLookParams].self, from: data)
        XCTAssertEqual(back, FilmLookParams.presets)
    }
}
