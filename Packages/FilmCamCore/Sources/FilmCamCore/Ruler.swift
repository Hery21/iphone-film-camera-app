import Foundation

/// How the ruler answers the finger: with resistance, so that a value can be set exactly.
public enum Ruler {

    /// Slower than this, in rulers a second, is careful setting; faster than that is a swipe.
    private static let slow = 0.4, fast = 2.0

    /// The change of the value for a movement of the finger, both as a fraction of the ruler.
    public static func amount(moved: Double, seconds: Double) -> Double {
        let speed = seconds > 0 ? abs(moved) / seconds : 0
        let haste = ExposureMath.clamp((speed - slow) / (fast - slow), 0, 1)
        return moved * (0.3 + 0.45 * haste)
    }
}
