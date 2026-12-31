#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import XCTest
@testable import FilmCamCore

final class LearnTests: XCTestCase {

    private func shot(_ seconds: Double = 1.0 / 100, iso: Double = 100, bias: Float = 0, kelvin: Float? = nil,
                      mode: CameraControls.Mode = .auto, meterError: Float = 0, focus: CGPoint? = nil,
                      tilt: Double? = 0, showsGrid: Bool = true, look: String = "Original",
                      minute: Double = 0) -> Shot {
        return Shot(photoID: UUID().uuidString, date: Date(timeIntervalSince1970: minute * 60), mode: mode,
                    exposure: Exposure(seconds: seconds, iso: iso), bias: bias, kelvin: kelvin, meterError: meterError,
                    focus: focus, tilt: tilt, showsGrid: showsGrid, lookName: look)
    }

    /// Photos that pass each lesson, in order.
    private lazy var good: [Int: [Shot]] = [
        1: [shot(), shot(), shot()],
        2: [shot(focus: CGPoint(x: 0.2, y: 0.8)), shot(focus: CGPoint(x: 0.7, y: 0.3))],
        3: [shot(tilt: 0.5)],
        4: [shot(bias: -1), shot(bias: 0), shot(bias: 1)],
        5: [shot(), shot(), shot()],
        6: [shot(1.0 / 640, mode: .shutter)],
        7: [shot(1.0 / 15, mode: .shutter)],
        8: [shot(1.0 / 60, mode: .shutter), shot(1.0 / 30, mode: .shutter), shot(1.0 / 15, mode: .shutter),
            shot(1.0 / 8, mode: .shutter)],
        9: [shot(1.0 / 30, mode: .shutter)],
        10: [shot(iso: 40, mode: .iso), shot(iso: 800, mode: .iso)],
        11: [shot(1.0 / 400, iso: 400, mode: .manual), shot(1.0 / 50, iso: 50, mode: .manual)],
        12: [shot(mode: .manual, meterError: 0.1), shot(mode: .manual, meterError: -1.1)],
        13: [shot(bias: 1), shot(bias: -1)],
        14: [shot(kelvin: 3000), shot(kelvin: 5500), shot(kelvin: 8000)],
        15: [shot(look: "Gold 200"), shot(look: "Classic Neg"), shot(look: "Mono 400")],
        16: [shot(look: "Mono 400")],
        17: [shot(minute: 0), shot(minute: 25)],
        18: [shot()],
        19: [shot(), shot(), shot()],
        20: (0..<12).map { _ in shot(look: "Gold 200") },
        21: [shot(), shot(), shot(bias: 1)],
        22: [shot(), shot(), shot()],
        23: [shot(), shot(tilt: 0.5), shot()],
        24: [shot(tilt: 0.5), shot(tilt: -0.5), shot()]
    ]

    // MARK: Contents

    func testLessonsInSixLevels() {
        XCTAssertEqual(Lesson.all.map { $0.number }, Array(1...24))
        XCTAssertEqual(Lesson.Level.people.title, "Light, angle and place")
        XCTAssertEqual(Set(Lesson.all.map { $0.level }), Set(Lesson.Level.allCases))
        XCTAssertEqual(Lesson.all.map { $0.level.rawValue }, Lesson.all.map { $0.level.rawValue }.sorted())
    }

    func testTextsAreCompleteAndFitTheSmallScreen() {
        for lesson in Lesson.all {
            for text in [lesson.title, lesson.idea, lesson.question, lesson.answer] { XCTAssertFalse(text.isEmpty) }
            XCTAssertFalse(lesson.steps.isEmpty, lesson.title)
            for step in lesson.steps { XCTAssertLessThanOrEqual(step.text.count, 80, step.text) }
        }
        XCTAssertEqual(Set(Situation.all.map { $0.name }).count, Situation.all.count)
        for situation in Situation.all { XCTAssertFalse(situation.tip.isEmpty) }
    }

    func testGuideStartsWithPeopleSelfiesAndScenery() {
        XCTAssertEqual(Situation.Group.allCases.map { $0.title }, ["People", "Selfies", "Scenery", "Everything else"])
        for group in Situation.Group.allCases { XCTAssertGreaterThanOrEqual(Situation.all(in: group).count, 4) }
        XCTAssertEqual(Situation.Group.allCases.flatMap { Situation.all(in: $0) }.count, Situation.all.count)
    }

    func testSelfiePagesUseTheFrontCameraAndTheOthersTheBack() {
        for situation in Situation.all {
            XCTAssertEqual(situation.setup.frontCamera, situation.group == .selfies, situation.name)
        }
        // A front camera has no flash on the 5s.
        for selfie in Situation.all(in: .selfies) { XCTAssertEqual(selfie.setup.flash, .off, selfie.name) }
        XCTAssertTrue(Situation.all(in: .selfies)[0].setup.summary.hasPrefix("Front camera"))
        XCTAssertNil(Lesson.all[0].setup.frontCamera)
    }

    func testSetupsNameFilmsThatExist() {
        for setup in Lesson.all.map({ $0.setup }) + Situation.all.map({ $0.setup }) {
            if let name = setup.lookName { XCTAssertEqual(FilmLookParams.named(name).name, name) }
        }
    }

    func testEveryPageShowsItsOwnAdvice() {
        XCTAssertEqual(Set(Situation.all.map { $0.demo }).count, Situation.all.count)
        XCTAssertEqual(Set(Lesson.all.map { $0.demo }).count, Lesson.all.count)
    }

    /// Steps are to be read: slowly, and in order again and again. Everything else swings forth and back.
    func testStepsPlayInOrderAndSlideShowsSwing() {
        let steps = DemoPlayback(demo: "selfie"), slide = DemoPlayback(demo: "brightness")
        XCTAssertGreaterThanOrEqual(steps.interval * 4, 1.8)
        XCTAssertEqual((0..<16).map(steps.frame), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 11, 11, 0, 1])
        XCTAssertEqual((0..<32).map(slide.frame),
                       Array(0...11) + Array(repeating: 11, count: 5) + (0...10).reversed() + [0, 0, 0, 0])
        let used = Set(Lesson.all.map { $0.demo } + Situation.all.map { $0.demo } + Feature.all.map { $0.demo })
        XCTAssertTrue(DemoPlayback.steps.isSubset(of: used), "\(DemoPlayback.steps.subtracting(used))")
    }

    /// The animations are images of the app, rendered by art/demos.py.
    func testEveryPageHasItsAnimation() {
        let resources = URL(fileURLWithPath: #file).deletingLastPathComponent()
            .appendingPathComponent("../../../../Resources").standardized
        let demos = Lesson.all.map { $0.demo } + Situation.all.map { $0.demo } + Feature.all.map { $0.demo }
        for demo in demos {
            let file = resources.appendingPathComponent("demo-\(demo).jpg")
            XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), demo)
        }
        let files = (try? FileManager.default.contentsOfDirectory(atPath: resources.path)) ?? []
        XCTAssertEqual(files.filter { $0.hasPrefix("demo-") }.count, Set(demos).count, "no unused ones")
    }

    func testFeaturesAreDescribed() {
        XCTAssertEqual(Set(Feature.all.map { $0.name }).count, Feature.all.count)
        for feature in Feature.all { XCTAssertFalse(feature.text.isEmpty, feature.name) }
        XCTAssertEqual(Set(Feature.all.map { $0.isFilmEffect }), [true, false])
    }

    // MARK: Lessons

    func testEveryLessonCanBeFinished() {
        for lesson in Lesson.all {
            var progress = LearnProgress()
            progress.start(lesson)
            let shots = good[lesson.number]!
            for (index, shot) in shots.enumerated() {
                let result = progress.add(shot)
                XCTAssertEqual(result, index == shots.count - 1 ? .finished : .accepted, "\(lesson.title) \(index)")
            }
            XCTAssertEqual(progress.shots(of: lesson).count, lesson.steps.count, lesson.title)
            XCTAssertTrue(progress.isFinished(lesson))
            XCTAssertNil(progress.current)
        }
    }

    func testChecksRefuseTheWrongSettings() {
        let bad: [(Int, [Shot])] = [
            (2, [shot(focus: CGPoint(x: 0.5, y: 0.5)), shot(focus: CGPoint(x: 0.52, y: 0.5))]),
            (3, [shot(tilt: 4)]), (3, [shot(showsGrid: false)]),
            (4, [shot(bias: 0)]),
            (6, [shot(1.0 / 125)]),
            (7, [shot(1.0 / 125)]),
            (10, [shot(iso: 40), shot(iso: 100)]),
            (11, [shot(1.0 / 400, iso: 400, mode: .manual), shot(1.0 / 50, iso: 400, mode: .manual)]),
            (11, [shot(1.0 / 400, iso: 400, mode: .manual), shot(1.0 / 300, iso: 300, mode: .manual)]),
            (12, [shot(mode: .auto)]),
            (15, [shot(look: "Gold 200"), shot(look: "Gold 200")]),
            (17, [shot(minute: 0), shot(minute: 5)]),
            (20, [shot(look: "Gold 200"), shot(look: "Mono 400")])
        ]
        for (number, shots) in bad {
            var progress = LearnProgress()
            progress.start(Lesson.all[number - 1])
            var last = LearnProgress.Result.accepted
            for shot in shots { last = progress.add(shot) }
            XCTAssertEqual(last, .notYet, "lesson \(number)")
        }
    }

    func testTaskLineFollowsTheSteps() {
        var progress = LearnProgress()
        XCTAssertNil(progress.task)
        let lesson = Lesson.all[3]
        progress.start(lesson)
        XCTAssertEqual(progress.task, "1/3  " + lesson.steps[0].text)
        _ = progress.add(shot(bias: -1))
        XCTAssertEqual(progress.task, "2/3  " + lesson.steps[1].text)
        progress.stop()
        XCTAssertNil(progress.task)
    }

    func testPhotosOutsideALessonDoNotCount() {
        var progress = LearnProgress()
        XCTAssertEqual(progress.add(shot()), .noLesson)
    }

    func testProgressIsRememberedAndStartingAgainKeepsTheTick() {
        var progress = LearnProgress()
        progress.start(Lesson.all[5])
        _ = progress.add(good[6]![0])
        progress.start(Lesson.all[16])
        _ = progress.add(good[17]![0])
        var restored = LearnProgress(data: progress.data)
        XCTAssertEqual(restored, progress)
        XCTAssertEqual(restored.add(good[17]![1]), .finished)
        restored.start(Lesson.all[5])
        XCTAssertTrue(restored.isFinished(Lesson.all[5]))
        XCTAssertEqual(LearnProgress(data: Data("x".utf8)), LearnProgress())
    }

    // MARK: Setting up the camera

    func testSetupTurnsTheDialAndFixesTheValue() {
        var controls = CameraControls()
        controls.select(.focus)
        controls.setUp(CameraSetup(mode: .shutter, shutter: 1.0 / 500, bias: -0.7),
                       metered: Reading(exposure: Exposure(seconds: 1.0 / 60, iso: 200)))
        XCTAssertEqual(controls.mode, .shutter)
        XCTAssertEqual(controls.manual, ManualControls(shutter: 1.0 / 500))
        XCTAssertEqual(controls.bias, -0.7)
        XCTAssertEqual(controls.selected, .shutter)
    }

    func testManualSetupStartsAtTheMeteredExposure() {
        var controls = CameraControls()
        controls.setUp(CameraSetup(mode: .manual), metered: Reading(exposure: Exposure(seconds: 1.0 / 60, iso: 200)))
        XCTAssertEqual(controls.manual, ManualControls(shutter: 1.0 / 60, iso: 200))
    }

    func testWhiteBalanceSetupHandsItToTheWheel() {
        var controls = CameraControls()
        controls.setUp(CameraSetup(kelvin: 3000), metered: Reading(exposure: Exposure(seconds: 1.0 / 60, iso: 200)))
        XCTAssertEqual(controls.manual.kelvin, 3000)
        XCTAssertEqual(controls.selected, .whiteBalance)
    }

    func testSetupChangesOnlyTheSettingsItNames() {
        var settings = CameraSettings()
        settings.lookName = "Mono 400"
        settings.lookStrength = 0.4
        settings.timer = .ten
        settings.setUp(CameraSetup(showsGrid: true))
        XCTAssertEqual(settings.lookName, "Mono 400")
        XCTAssertEqual(settings.lookStrength, 0.4)
        XCTAssertTrue(settings.showsGrid)
        XCTAssertEqual(settings.timer, .ten)
        settings.setUp(CameraSetup(lookName: "Gold 200", flash: .on, timer: .off))
        XCTAssertEqual(settings.lookName, "Gold 200")
        XCTAssertEqual(settings.lookStrength, 1)
        XCTAssertEqual(settings.flash, .on)
        XCTAssertEqual(settings.timer, .off)
    }

    func testSummaryReadsLikeTheCamera() {
        let setup = CameraSetup(mode: .shutter, shutter: 1.0 / 125, bias: -0.7, lookName: "Cine 500T")
        XCTAssertEqual(setup.summary, "S 1/125 · -0.7 EV · Cine 500T")
        XCTAssertEqual(CameraSetup(kelvin: 5500, showsGrid: true).summary, "AUTO · 5500 K · Grid")
    }
}
