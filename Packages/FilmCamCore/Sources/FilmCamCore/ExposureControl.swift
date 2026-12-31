import Foundation

public struct Exposure: Codable, Equatable {
    public var seconds: Double
    public var iso: Double

    public init(seconds: Double, iso: Double) {
        self.seconds = seconds
        self.iso = iso
    }
}

/// The brightness drag, and how exposure is written.
public enum ExposureControl {

    private static let biasLimit: Float = 2

    /// `dragUp` is the finger's way up as a fraction of the picture's height; the whole height is four stops.
    public static func bias(start: Float, dragUp: Float) -> Float {
        return min(max(start + dragUp * 4, -biasLimit), biasLimit)
    }

    public static func biasLabel(_ bias: Float) -> String {
        let rounded = (bias * 10).rounded() / 10
        return rounded == 0 ? "0.0 EV" : String(format: "%+.1f EV", Double(rounded))
    }

    /// A light meter of seven characters: the pointer stands on the error in stops, 0 in the middle.
    public static func meter(_ stops: Float) -> String {
        var scale = Array("-··0··+")
        if stops.isFinite { scale[Int(min(max(stops, -3), 3).rounded()) + 3] = "▼" }
        return String(scale)
    }
}
