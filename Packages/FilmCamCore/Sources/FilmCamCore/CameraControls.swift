import Foundation

/// What the camera's sensor and shutter can do.
public struct ExposureLimits: Equatable {
    public let iso: ClosedRange<Double>
    /// Seconds.
    public let shutter: ClosedRange<Double>

    public init(iso: ClosedRange<Double>, shutter: ClosedRange<Double>) {
        self.iso = iso
        self.shutter = shutter
    }
}

/// What the user fixed by hand; nil means automatic.
public struct ManualControls: Equatable {
    public var shutter: Double?
    public var iso: Double?
    /// 0 (near) ... 1 (far)
    public var focus: Float?
    public var kelvin: Float?

    public init(shutter: Double? = nil, iso: Double? = nil, focus: Float? = nil, kelvin: Float? = nil) {
        self.shutter = shutter
        self.iso = iso
        self.focus = focus
        self.kelvin = kelvin
    }

    public var fixesExposure: Bool { return shutter != nil || iso != nil }
}

/// What the camera does by itself at the moment.
public struct Reading: Equatable {
    public var exposure: Exposure
    public var kelvin: Float
    /// 0 (near) ... 1 (far)
    public var focus: Float

    public init(exposure: Exposure, kelvin: Float = 5500, focus: Float = 0.8) {
        self.exposure = exposure
        self.kelvin = kelvin
        self.focus = focus
    }
}

/// The mode, the setting that the ruler changes, and what has been fixed by hand.
public struct CameraControls: Equatable {

    /// In the order they stand on the switch.
    public enum Mode: Int, Codable, CaseIterable {
        case auto, shutter, iso, manual
    }

    public enum Setting: CaseIterable {
        case shutter, iso, brightness, whiteBalance, focus
    }

    private static let kelvin: ClosedRange<Float> = 2500...10000

    public private(set) var mode = Mode.auto
    /// What the ruler changes.
    public private(set) var selected = Setting.brightness
    public private(set) var manual = ManualControls()
    /// Stops brighter or darker than metered. Always 0 in manual, where there is nothing to correct.
    public var bias: Float = 0 {
        didSet { if mode == .manual { bias = 0 } }
    }

    public init() {}

    /// AUTO makes everything automatic, white balance, focus and brightness too.
    public mutating func select(_ new: Mode, metered: Reading) {
        if new == .auto {
            self = CameraControls()
        } else if new != mode {
            // What the mode fixes starts at the current exposure, so the picture does not jump.
            manual.shutter = new == .iso ? nil : manual.shutter ?? metered.exposure.seconds
            manual.iso = new == .shutter ? nil : manual.iso ?? metered.exposure.iso
            updateMode()
        }
        if new != .auto { selected = new == .iso ? .iso : .shutter }
    }

    /// A tap on a value: the ruler is for that setting now. Nothing changes until the ruler moves.
    public mutating func select(_ setting: Setting) {
        if setting == .brightness, mode == .manual { return }
        selected = setting
    }

    /// Makes the selected setting automatic again.
    public mutating func reset() {
        switch selected {
        case .shutter: manual.shutter = nil
        case .iso: manual.iso = nil
        case .brightness: bias = 0
        case .whiteBalance: manual.kelvin = nil
        case .focus: manual.focus = nil
        }
        updateMode()
    }

    /// `amount` is a fraction of the setting's whole range. A setting that was automatic starts where the camera is.
    public mutating func adjust(by amount: Double, metered: Reading, limits: ExposureLimits) {
        let position = ExposureMath.clamp(self.position(metered: metered, limits: limits) + amount, 0, 1)
        func value(in range: ClosedRange<Double>) -> Double {
            return ExposureMath.logValue(slider: position, lo: range.lowerBound, hi: range.upperBound)
        }
        func value(in range: ClosedRange<Float>) -> Float {
            return range.lowerBound + Float(position) * (range.upperBound - range.lowerBound)
        }
        switch selected {
        case .shutter: manual.shutter = value(in: limits.shutter)
        case .iso: manual.iso = value(in: limits.iso)
        case .brightness: bias = value(in: -2...2)
        case .whiteBalance: manual.kelvin = value(in: CameraControls.kelvin)
        case .focus: manual.focus = value(in: 0...1)
        }
        updateMode()
    }

    /// The mode is what the hand-set values of shutter and ISO amount to.
    private mutating func updateMode() {
        switch (manual.shutter, manual.iso) {
        case (nil, nil): mode = .auto
        case (_, nil): mode = .shutter
        case (nil, _): mode = .iso
        default: mode = .manual
        }
        if mode == .manual { bias = 0 }
    }

    /// Where the selected setting stands in its range, 0...1.
    public func position(metered: Reading, limits: ExposureLimits) -> Double {
        func position(of value: Double, in range: ClosedRange<Double>) -> Double {
            return ExposureMath.logSlider(value: value, lo: range.lowerBound, hi: range.upperBound)
        }
        func position(of value: Float, in range: ClosedRange<Float>) -> Double {
            return ExposureMath.clamp(Double((value - range.lowerBound) / (range.upperBound - range.lowerBound)), 0, 1)
        }
        switch selected {
        case .shutter: return position(of: manual.shutter ?? metered.exposure.seconds, in: limits.shutter)
        case .iso: return position(of: manual.iso ?? metered.exposure.iso, in: limits.iso)
        case .brightness: return position(of: bias, in: -2...2)
        case .whiteBalance: return position(of: manual.kelvin ?? metered.kelvin, in: CameraControls.kelvin)
        case .focus: return position(of: manual.focus ?? metered.focus, in: 0...1)
        }
    }

    /// Starts over with `setup`. What its mode fixes without a value starts at the metered exposure.
    public mutating func setUp(_ setup: CameraSetup, metered: Reading) {
        self = CameraControls()
        select(setup.mode, metered: metered)
        if let shutter = setup.shutter { manual.shutter = shutter }
        if let iso = setup.iso { manual.iso = iso }
        bias = setup.bias
        manual.kelvin = setup.kelvin
        if setup.kelvin != nil, mode == .auto, bias == 0 { selected = .whiteBalance }
    }
}
