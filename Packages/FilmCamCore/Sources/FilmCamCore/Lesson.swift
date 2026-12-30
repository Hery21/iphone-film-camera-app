#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// How a photo was taken, for checking a lesson's task.
public struct Shot: Codable, Equatable {
    /// The kept original, see `OriginalsStore`.
    public let photoID: String
    public let date: Date
    public let mode: CameraControls.Mode
    public let exposure: Exposure
    public let bias: Float
    public let kelvin: Float?
    public let meterError: Float
    /// Where the user last tapped, as a fraction of the picture.
    public let focus: CGPoint?
    public let tilt: Double?
    public let showsGrid: Bool
    public let lookName: String

    public init(photoID: String, date: Date, mode: CameraControls.Mode, exposure: Exposure, bias: Float,
                kelvin: Float?, meterError: Float, focus: CGPoint?, tilt: Double?, showsGrid: Bool, lookName: String) {
        self.photoID = photoID
        self.date = date
        self.mode = mode
        self.exposure = exposure
        self.bias = bias
        self.kelvin = kelvin
        self.meterError = meterError
        self.focus = focus
        self.tilt = tilt
        self.showsGrid = showsGrid
        self.lookName = lookName
    }
}

/// One idea, a task on the camera, and a question to the photos.
public struct Lesson {

    public enum Level: Int, CaseIterable {
        case see = 1, time, exposure, color, story, people

        public var title: String {
            switch self {
            case .see: return "See"
            case .time: return "Time"
            case .exposure: return "Exposure"
            case .color: return "Colour and mood"
            case .story: return "Tell a story"
            case .people: return "Light, angle and place"
            }
        }
    }

    /// One photo of the task.
    public struct Step {
        public let text: String
        /// Whether the photo does what the step asks, given the photos of the steps before.
        let accepts: (Shot, [Shot]) -> Bool

        init(_ text: String, _ accepts: @escaping (Shot, [Shot]) -> Bool = { _, _ in true }) {
            self.text = text
            self.accepts = accepts
        }
    }

    public let number: Int
    public let level: Level
    public let title: String
    public let idea: String
    public let setup: CameraSetup
    public let steps: [Step]
    public let question: String
    public let answer: String

    /// The animated example, see art/demos.py.
    public var demo: String {
        return ["closer", "focus", "thirds", "brightness", "light", "freeze", "shutter", "shake", "panning", "iso",
                "triangle", "meter", "whiteblack", "balance", "film", "mono", "hours", "layers", "story", "roll",
                "window", "angle", "place", "horizon"][number - 1]
    }
}

/// Which lessons are done, and how far the current one is.
public struct LearnProgress: Codable, Equatable {

    public enum Result {
        case noLesson, notYet, accepted, finished
    }

    private var number: Int?
    private var shots: [Shot] = []
    private var finished: [Int: [Shot]] = [:]

    public init() {}

    /// Nothing done when `data` is missing or from an incompatible version.
    public init(data: Data?) {
        self = data.flatMap { try? JSONDecoder().decode(LearnProgress.self, from: $0) } ?? LearnProgress()
    }

    public var data: Data? { return try? JSONEncoder().encode(self) }

    public var current: Lesson? { return number.flatMap { number in Lesson.all.first { $0.number == number } } }

    /// What to do now, for the line over the picture.
    public var task: String? {
        return current.map { "\(shots.count + 1)/\($0.steps.count)  \($0.steps[shots.count].text)" }
    }

    public mutating func start(_ lesson: Lesson) {
        number = lesson.number
        shots = []
    }

    public mutating func stop() {
        number = nil
        shots = []
    }

    public mutating func add(_ shot: Shot) -> Result {
        guard let lesson = current else { return .noLesson }
        guard lesson.steps[shots.count].accepts(shot, shots) else { return .notYet }
        shots.append(shot)
        guard shots.count == lesson.steps.count else { return .accepted }
        finished[lesson.number] = shots
        stop()
        return .finished
    }

    public func isFinished(_ lesson: Lesson) -> Bool { return finished[lesson.number] != nil }

    /// The photos the lesson was finished with.
    public func shots(of lesson: Lesson) -> [Shot] { return finished[lesson.number] ?? [] }
}
