import Foundation

/// Decisions about exposure that need no camera: brightness drag, and shutter or ISO priority.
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

    /// One step of the priority modes: moves the free value (ISO or seconds) towards the right exposure.
    ///
    /// `offset` is the meter's reading in stops, negative when too dark. Half the error is corrected at a time, because
    /// the reading lags a few frames behind and a full correction would swing.
    public static func adjusted(_ value: Double, offset: Double, min lo: Double, max hi: Double) -> Double {
        guard offset.isFinite, abs(offset) >= 0.1 else { return value }
        return ExposureMath.clamp(value * pow(2, -offset / 2), lo, hi)
    }
}
