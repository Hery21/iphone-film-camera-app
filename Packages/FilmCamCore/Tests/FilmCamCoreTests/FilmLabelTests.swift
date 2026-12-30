import XCTest
@testable import FilmCamCore

final class FilmLabelTests: XCTestCase {

    private let labels = FilmLookParams.presets.map { $0.label }

    func testNoTwoFilmsLookAlike() {
        XCTAssertEqual(Set(labels.map { $0.base }).count, labels.count)
        XCTAssertEqual(Set(labels.map { "\($0.pattern) \($0.accent)" }).count, labels.count)
    }

    func testEveryNameCanBeReadOnItsLabel() {
        for (preset, label) in zip(FilmLookParams.presets, labels) {
            XCTAssertGreaterThanOrEqual(FilmLabel.contrast(label.base, label.ink), 4.5, preset.name)
        }
    }

    func testSpeedAndKindFitTheLabel() {
        for (preset, label) in zip(FilmLookParams.presets, labels) {
            XCTAssertFalse(label.speed.isEmpty, preset.name)
            XCTAssertLessThanOrEqual(label.speed.count, 4, preset.name)
            XCTAssertLessThanOrEqual(label.kind.count, 9, preset.name)
        }
    }

    func testAFilmNamingItsSpeedShowsThatSpeed() {
        for (preset, label) in zip(FilmLookParams.presets, labels) {
            guard let number = preset.name.split(separator: " ").last, let value = Int(number.prefix { $0.isNumber }),
                  value >= 50, !number.hasSuffix("s"), preset.name != "Disposable 98" else { continue }
            XCTAssertEqual(label.speed, "\(value)", preset.name)
        }
    }

    func testContrastOfBlackOnWhiteIsTheLargestThereIs() {
        XCTAssertEqual(FilmLabel.contrast(0x000000, 0xFFFFFF), 21, accuracy: 0.01)
        XCTAssertEqual(FilmLabel.contrast(0x777777, 0x777777), 1, accuracy: 0.01)
    }
}
