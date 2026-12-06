import Foundation

/// Pure math for manual exposure controls. No Apple camera frameworks.
public enum ExposureMath {

    public static func clamp(_ value: Double, _ lo: Double, _ hi: Double) -> Double {
        return min(max(value, lo), hi)
    }

    /// Maps a slider position (0...1) onto a log scale between `lo` and `hi`.
    public static func logValue(slider t: Double, lo: Double, hi: Double) -> Double {
        let t = clamp(t, 0, 1)
        guard lo > 0, hi > lo else { return lo }
        return lo * pow(hi / lo, t)
    }

    /// Inverse of `logValue`: returns the slider position (0...1) for `value`.
    public static func logSlider(value: Double, lo: Double, hi: Double) -> Double {
        guard lo > 0, hi > lo else { return 0 }
        let v = clamp(value, lo, hi)
        return log(v / lo) / log(hi / lo)
    }

    /// Shutter duration in seconds for a slider position.
    public static func shutterSeconds(slider t: Double, min lo: Double, max hi: Double) -> Double {
        return logValue(slider: t, lo: lo, hi: hi)
    }

    /// ISO for a slider position.
    public static func iso(slider t: Double, min lo: Double, max hi: Double) -> Double {
        return logValue(slider: t, lo: lo, hi: hi)
    }

    /// Human-readable shutter speed: "1/250" for fast speeds, "0.5s" / "2.0s" for slow ones.
    public static func shutterLabel(_ seconds: Double) -> String {
        guard seconds > 0 else { return "-" }
        if seconds >= 0.5 {
            return String(format: "%.1fs", seconds)
        }
        return "1/\(Int((1.0 / seconds).rounded()))"
    }
}
