import Foundation

/// Watches how long preview frames take and says when to leave out the costly effects (below 20 fps).
public struct PreviewBudget {

    public private(set) var isLite = false
    private var slowFrames = 0

    public init() {}

    public mutating func record(seconds: Double) {
        slowFrames = max(0, slowFrames + (seconds > 1.0 / 20 ? 1 : -1))
        if slowFrames >= 10 { isLite = true }
    }
}
