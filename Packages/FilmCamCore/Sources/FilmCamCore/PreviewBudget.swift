import Foundation

/// Watches how long preview frames take and says what to save. A frame that is not done when the next one arrives
/// makes that one drop out, which halves the speed.
public struct PreviewBudget {

    public enum Detail: Int {
        case full
        /// Fewer pixels, all effects.
        case small
        /// Without the costly effects as well.
        case lite
    }

    public private(set) var detail = Detail.full
    private var slowFrames = 0

    public init() {}

    /// Never back to more detail: that would flicker.
    public mutating func record(seconds: Double) {
        slowFrames = max(0, slowFrames + (seconds > 0.031 ? 1 : -1))
        if slowFrames >= 15, let less = Detail(rawValue: detail.rawValue + 1) {
            detail = less
            slowFrames = 0
        }
    }
}
