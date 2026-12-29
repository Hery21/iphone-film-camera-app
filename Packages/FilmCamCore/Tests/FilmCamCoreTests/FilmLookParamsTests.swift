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

    func testFilmsAskedForAreThere() {
        let names = ["Classic Neg", "Nostalgic Neg", "Green 200", "Classic Chrome", "Vivid 100F", "Bleach Bypass",
                     "Pro Neg", "Gold 200", "Cine 500T"]
        for name in names { XCTAssertEqual(FilmLookParams.named(name).name, name) }
    }

    func testEveryFilmSaysWhatItIsFor() {
        for preset in FilmLookParams.presets {
            XCTAssertFalse(preset.blurb.isEmpty, preset.name)
            XCTAssertLessThanOrEqual(preset.blurb.count, 16, preset.name)
        }
        XCTAssertEqual(Set(FilmLookParams.presets.map { $0.blurb }).count, FilmLookParams.presets.count)
    }

    func testCodableRoundTrip() throws {
        let data = try JSONEncoder().encode(FilmLookParams.presets)
        let back = try JSONDecoder().decode([FilmLookParams].self, from: data)
        XCTAssertEqual(back, FilmLookParams.presets)
    }

    func testStrengthScalesTowardsNeutral() {
        let look = FilmLookParams(name: "x", contrast: 1.4, saturation: 0, fade: 0.6, warmth: -0.4, splitTone: 0.2, tint: 0.4, greenShadows: 0.6,
                                  grain: 0.8, vignette: 0.2, halation: 0.6, lightLeak: 0.4, dust: 1, dateStamp: true)
        let half = look.scaled(by: 0.5)
        XCTAssertEqual(half.contrast, 1.2, accuracy: 1e-9)
        XCTAssertEqual(half.saturation, 0.5, accuracy: 1e-9)
        XCTAssertEqual(half.warmth, -0.2, accuracy: 1e-9)
        XCTAssertEqual(half.halation, 0.3, accuracy: 1e-9)
        XCTAssertEqual(half.tint, 0.2, accuracy: 1e-9)
        XCTAssertEqual(half.greenShadows, 0.3, accuracy: 1e-9)
        XCTAssertTrue(half.dateStamp, "the stamp is on or off, never faint")
        XCTAssertEqual(look.scaled(by: 1), look)
    }

    func testZeroStrengthLeavesOnlyTheDateStamp() {
        for preset in FilmLookParams.presets {
            var none = preset.scaled(by: 0)
            none.dateStamp = false
            XCTAssertTrue(none.isNeutral, preset.name)
        }
    }

    func testDateStampLooksLikeAnOldCompactCamera() {
        let utc = TimeZone(secondsFromGMT: 0)!
        XCTAssertEqual(DateStamp.text(for: Date(timeIntervalSince1970: 915_148_800), timeZone: utc), "'99  1  1")
    }
}
