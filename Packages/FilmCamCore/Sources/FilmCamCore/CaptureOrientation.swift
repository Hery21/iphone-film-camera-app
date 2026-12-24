import Foundation

/// How the phone is held, from gravity, so landscape photos are upright even with rotation lock on.
public enum CaptureOrientation {
    case portrait, portraitUpsideDown
    /// Landscape, named after the side the home button is on.
    case homeRight, homeLeft

    /// `x` and `y` are gravity in g along the screen's right and top edges. A phone that lies flat or is held
    /// diagonally keeps its last orientation.
    public func updated(x: Double, y: Double) -> CaptureOrientation {
        if abs(x) > 0.5, abs(x) > abs(y) * 1.5 { return x < 0 ? .homeRight : .homeLeft }
        if abs(y) > 0.5, abs(y) > abs(x) * 1.5 { return y < 0 ? .portrait : .portraitUpsideDown }
        return self
    }

    /// Degrees the phone leans from the nearest upright or level position (-45...45); nil when it lies flat.
    public static func tilt(x: Double, y: Double) -> Double? {
        guard x * x + y * y > 0.25 else { return nil }
        return (atan2(x, -y) * 180 / .pi).remainder(dividingBy: 90)
    }
}
