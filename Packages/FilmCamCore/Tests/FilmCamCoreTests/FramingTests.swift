#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import XCTest
@testable import FilmCamCore

final class FramingTests: XCTestCase {

    private let portrait = CGSize(width: 300, height: 400)

    func testFourThirdsKeepsTheWholeSensor() {
        XCTAssertEqual(AspectRatio.fourThree.crop(portrait), CGRect(x: 0, y: 0, width: 300, height: 400))
    }

    func testSquareCropIsCentred() {
        XCTAssertEqual(AspectRatio.square.crop(portrait), CGRect(x: 0, y: 50, width: 300, height: 300))
    }

    func testSixteenNineFollowsTheLongSide() {
        XCTAssertEqual(AspectRatio.sixteenNine.crop(portrait), CGRect(x: 37.5, y: 0, width: 225, height: 400))
        XCTAssertEqual(AspectRatio.sixteenNine.crop(CGSize(width: 400, height: 300)),
                       CGRect(x: 0, y: 37.5, width: 400, height: 225))
    }

    func testFitCentresInsideBounds() {
        let bounds = CGRect(x: 0, y: 10, width: 300, height: 600)
        XCTAssertEqual(Framing.fit(portrait, in: bounds), CGRect(x: 0, y: 110, width: 300, height: 400))
    }

    // The sensor's point of interest has its origin top-left with the phone in landscape, home button right.
    func testTapMapsToTheRotatedSensor() {
        let p = Framing.sensorPoint(u: 0.25, v: 0.1, frame: portrait, aspect: .fourThree, mirrored: false)
        XCTAssertEqual(p.x, 0.1, accuracy: 1e-9)
        XCTAssertEqual(p.y, 0.75, accuracy: 1e-9)
    }

    func testMirroredTapFlipsAcross() {
        let p = Framing.sensorPoint(u: 0.25, v: 0.1, frame: portrait, aspect: .fourThree, mirrored: true)
        XCTAssertEqual(p.x, 0.1, accuracy: 1e-9)
        XCTAssertEqual(p.y, 0.25, accuracy: 1e-9)
    }

    func testTapInACropIsOffsetByTheCrop() {
        let p = Framing.sensorPoint(u: 0.5, v: 0, frame: portrait, aspect: .square, mirrored: false)
        XCTAssertEqual(p.x, 0.125, accuracy: 1e-9)
        XCTAssertEqual(p.y, 0.5, accuracy: 1e-9)
    }
}
