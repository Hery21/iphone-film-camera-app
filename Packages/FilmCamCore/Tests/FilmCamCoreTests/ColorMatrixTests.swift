import XCTest
@testable import FilmCamCore

final class ColorMatrixTests: XCTestCase {

    private func assertEqual(_ a: [Double], _ b: [Double], line: UInt = #line) {
        for (x, y) in zip(a, b) { XCTAssertEqual(x, y, accuracy: 1e-9, line: line) }
    }

    func testNeutralLookChangesNothing() {
        assertEqual(FilmLookParams.original.colorMatrix.apply([0.2, 0.5, 0.9]), [0.2, 0.5, 0.9])
    }

    func testContrastPivotsOnMiddleGrey() {
        let m = FilmLookParams(name: "", contrast: 1.5).colorMatrix
        assertEqual(m.apply([0.5, 0.5, 0.5]), [0.5, 0.5, 0.5])
        assertEqual(m.apply([0.7, 0.3, 0.5]), [0.8, 0.2, 0.5])
    }

    func testZeroSaturationIsGreyAndKeepsGreys() {
        let m = FilmLookParams(name: "", saturation: 0).colorMatrix
        let c = m.apply([1, 0, 0])
        assertEqual(c, [0.2126, 0.2126, 0.2126])
        assertEqual(m.apply([0.4, 0.4, 0.4]), [0.4, 0.4, 0.4])
    }

    func testFadeLiftsBlackButNotWhite() {
        let m = FilmLookParams(name: "", fade: 1).colorMatrix
        XCTAssertGreaterThan(m.apply([0, 0, 0])[0], 0.1)
        assertEqual(m.apply([1, 1, 1]), [1, 1, 1])
    }

    func testWarmthTradesBlueForRed() {
        let c = FilmLookParams(name: "", warmth: 1).colorMatrix.apply([0.5, 0.5, 0.5])
        XCTAssertGreaterThan(c[0], 0.5)
        XCTAssertLessThan(c[2], 0.5)
    }

    func testSplitToneCoolsShadowsAndWarmsHighlights() {
        let m = FilmLookParams(name: "", splitTone: 1).colorMatrix
        let shadow = m.apply([0.2, 0.2, 0.2]), highlight = m.apply([0.8, 0.8, 0.8])
        XCTAssertLessThan(shadow[0], shadow[2])
        XCTAssertGreaterThan(highlight[0], highlight[2])
    }

    func testTintGoesFromGreenToMagenta() {
        XCTAssertGreaterThan(FilmLookParams(name: "", tint: 1).colorMatrix.apply([0.5, 0.5, 0.5])[0],
                             FilmLookParams(name: "", tint: 1).colorMatrix.apply([0.5, 0.5, 0.5])[1])
        let green = FilmLookParams(name: "", tint: -1).colorMatrix.apply([0.5, 0.5, 0.5])
        XCTAssertGreaterThan(green[1], green[0])
        XCTAssertEqual(green[0], green[2], accuracy: 1e-9)
    }

    func testGreenShadowsLeaveMiddleGreyAlone() {
        let m = FilmLookParams(name: "", greenShadows: 1).colorMatrix
        assertEqual(m.apply([0.5, 0.5, 0.5]), [0.5, 0.5, 0.5])
        let shadow = m.apply([0.2, 0.2, 0.2]), highlight = m.apply([0.8, 0.8, 0.8])
        XCTAssertGreaterThan(shadow[1], shadow[0])
        XCTAssertLessThan(highlight[1], highlight[0])
    }

    func testThenAppliesInOrder() {
        let double = ColorMatrix(rows: [[2, 0, 0], [0, 2, 0], [0, 0, 2]], bias: [0, 0, 0])
        let shift = ColorMatrix(rows: [[1, 0, 0], [0, 1, 0], [0, 0, 1]], bias: [0.1, 0, 0])
        assertEqual(shift.then(double).apply([0.1, 0.1, 0.1]), [0.4, 0.2, 0.2])
    }
}
