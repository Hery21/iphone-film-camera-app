import XCTest
@testable import FilmCamCore

final class ExposureFollowerTests: XCTestCase {

    private let limits = ExposureLimits(iso: 50...1600, shutter: 1.0 / 8000...1.0 / 3)

    func testTheFreeValueKeepsTheBrightness() {
        let follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 100, iso: 200))
        XCTAssertEqual(follower.exposure(shutter: 1.0 / 200, iso: nil, limits: limits).iso, 400, accuracy: 0.01)
        XCTAssertEqual(follower.exposure(shutter: nil, iso: 400, limits: limits).seconds, 1.0 / 200, accuracy: 1e-6)
        XCTAssertEqual(follower.exposure(shutter: 0.1, iso: 50, limits: limits), Exposure(seconds: 0.1, iso: 50))
        XCTAssertEqual(follower.exposure(shutter: 1, iso: 50, limits: limits).seconds, 1.0 / 3, "what the hardware can")
    }

    /// Turning to a very short time and back must not leave the picture dark until it has recovered in steps.
    func testBrightnessIsRememberedWhileTheIsoIsAtItsEnd() {
        var follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 100, iso: 400))
        XCTAssertEqual(follower.exposure(shutter: 1.0 / 8000, iso: nil, limits: limits).iso, 1600)
        for _ in 0..<50 { follower.follow(offset: -4, shutter: 1.0 / 8000, iso: nil, limits: limits) }
        XCTAssertEqual(follower.exposure(shutter: 1.0 / 100, iso: nil, limits: limits).iso, 400, accuracy: 0.01)
    }

    func testComesBackFromTheEndWhenItGetsBrighter() {
        var follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 10, iso: 1600))
        follower.follow(offset: 2, shutter: 1.0 / 100, iso: nil, limits: limits)
        XCTAssertLessThan(follower.exposure(shutter: 1.0 / 100, iso: nil, limits: limits).iso, 1600)
    }

    func testFollowsTheLightInSmallSteps() {
        var follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 100, iso: 100))
        var before = 100.0
        var error = -2.0
        for _ in 0..<40 {
            follower.follow(offset: error, shutter: 1.0 / 100, iso: nil, limits: limits)
            let iso = follower.exposure(shutter: 1.0 / 100, iso: nil, limits: limits).iso
            XCTAssertLessThanOrEqual(log2(iso / before), 0.35)
            error += log2(iso / before)
            before = iso
        }
        XCTAssertEqual(error, 0, accuracy: 0.11)
    }

    func testDoesNotSwingWhenTheReadingLagsBehind() {
        var follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 100, iso: 100))
        var errors = [-2.0, -2.0, -2.0]
        for _ in 0..<60 {
            follower.follow(offset: errors[errors.count - 3], shutter: 1.0 / 100, iso: nil, limits: limits)
            errors.append(-2 + log2(follower.exposure(shutter: 1.0 / 100, iso: nil, limits: limits).iso / 100))
        }
        XCTAssertLessThan(errors.max()!, 0.35)
        XCTAssertEqual(errors.last!, 0, accuracy: 0.15)
    }

    func testIgnoresNoiseAndNonsense() {
        var follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 100, iso: 100))
        for offset in [0.05, -0.05, .nan, .infinity] {
            XCTAssertFalse(follower.follow(offset: offset, shutter: 1.0 / 100, iso: nil, limits: limits))
        }
        XCTAssertEqual(follower.exposure(shutter: 1.0 / 100, iso: nil, limits: limits).iso, 100, accuracy: 0.01)
    }
}

final class LatestTests: XCTestCase {

    func testOnlyTheNewestIsLeftAndOnlyTheFirstCallsForAPickup() {
        let latest = Latest<Int>()
        XCTAssertTrue(latest.put(1))
        XCTAssertFalse(latest.put(2))
        XCTAssertFalse(latest.put(3))
        XCTAssertEqual(latest.take(), 3)
        XCTAssertNil(latest.take())
        XCTAssertTrue(latest.put(4))
    }

    func testNothingIsStuckBetweenThreads() {
        let latest = Latest<Int>(), queue = DispatchQueue(label: "test")
        var seen: [Int] = []
        for value in 1...2000 where latest.put(value) {
            queue.async { if let value = latest.take() { seen.append(value) } }
        }
        queue.sync {}
        XCTAssertEqual(seen.last, 2000)
        XCTAssertEqual(seen, seen.sorted())
    }
}
