import Foundation

/// The exposure when the user fixed shutter, ISO or both. The free one keeps the picture as bright as it was, and
/// follows the light in small steps.
public struct ExposureFollower {

    /// The share of the error corrected at each reading. The reading lags a few frames, so more would swing.
    private static let gain = 0.15

    /// Seconds times ISO that make the picture right. Remembered even where the hardware cannot reach it.
    private var light: Double

    public init(metered: Exposure) { light = metered.seconds * metered.iso }

    public func exposure(shutter: Double?, iso: Double?, limits: ExposureLimits) -> Exposure {
        let seconds = ExposureMath.clamp(shutter ?? light / (iso ?? limits.iso.lowerBound),
                                         limits.shutter.lowerBound, limits.shutter.upperBound)
        return Exposure(seconds: seconds, iso: ExposureMath.clamp(iso ?? light / seconds,
                                                                  limits.iso.lowerBound, limits.iso.upperBound))
    }

    /// `offset` is the meter's reading in stops, negative when too dark. Returns whether the exposure changes.
    @discardableResult
    public mutating func follow(offset: Double, shutter: Double?, iso: Double?, limits: ExposureLimits) -> Bool {
        guard offset.isFinite, abs(offset) >= 0.1 else { return false }
        let real = exposure(shutter: shutter, iso: iso, limits: limits)
        let reached = real.seconds * real.iso
        // At the end of the range and asked for more: there is nothing to learn.
        if reached < light * 0.999, offset < 0 { return false }
        if reached > light * 1.001, offset > 0 { return false }
        light = reached * pow(2, -offset * ExposureFollower.gain)
        return true
    }
}
