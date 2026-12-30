/// How an animated example plays: which of its frames is shown at which tick, and how long a tick is.
public struct DemoPlayback {

    /// As rendered by art/demos.py.
    public static let frames = 12

    /// Examples that go step by step, with something to read at each.
    static let steps: Set<String> = [
        "thirds", "whiteblack", "window", "angle", "place", "horizon", "portrait", "group", "backlit", "selfie", "friends",
        "selfieview", "selfienight", "flash", "sunset", "woods", "nightstreet", "silhouette", "concert", "food", "story", "film"
    ]

    private let isStepwise: Bool

    public init(demo: String) { isStepwise = DemoPlayback.steps.contains(demo) }

    /// In seconds.
    public var interval: Double { return isStepwise ? 0.5 : 0.18 }

    public func frame(at tick: Int) -> Int {
        let last = DemoPlayback.frames - 1
        if isStepwise { return min(tick % (last + 3), last) }
        // Forth, a rest, back, a rest.
        let back = last + 5
        let position = tick % (2 * back)
        return position < back ? min(position, last) : max(last - (position - back), 0)
    }
}
