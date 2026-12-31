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
    public mutating func select(_ new: Mode, metered: Exposure) {
        if new == .auto { self = CameraControls() } else { fixExposure(new, metered: metered) }
    }

    /// What the mode fixes starts at the current exposure, so the picture does not jump.
    private mutating func fixExposure(_ new: Mode, metered: Exposure) {
        if new != mode {
            mode = new
            manual.shutter = mode == .shutter || mode == .manual ? metered.seconds : nil
            manual.iso = mode == .iso || mode == .manual ? metered.iso : nil
            if mode == .manual { bias = 0 }
        }
        selected = settingOfMode
    }

    /// A tap on the display: hands the setting to the ruler. White balance and focus become manual with that.
    public mutating func select(_ setting: Setting) {
        switch setting {
        case .shutter: if manual.shutter == nil { return }
        case .iso: if manual.iso == nil { return }
        case .brightness: if mode == .manual { return }
        case .whiteBalance: manual.kelvin = manual.kelvin ?? 5500
        case .focus: manual.focus = manual.focus ?? 0.8
        }
        selected = setting
    }

    /// Makes the selected setting automatic again.
    public mutating func reset(metered: Exposure) {
        switch selected {
        case .shutter, .iso: fixExposure(.auto, metered: metered)
        case .brightness: bias = 0
        case .whiteBalance:
            manual.kelvin = nil
            selected = settingOfMode
        case .focus:
            manual.focus = nil
            selected = settingOfMode
        }
    }

    /// `amount` is a fraction of the setting's whole range.
    public mutating func adjust(by amount: Double, metered: Exposure, limits: ExposureLimits) {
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
    }

    /// Where the selected setting stands in its range, 0...1.
    public func position(metered: Exposure, limits: ExposureLimits) -> Double {
        func position(of value: Double, in range: ClosedRange<Double>) -> Double {
            return ExposureMath.logSlider(value: value, lo: range.lowerBound, hi: range.upperBound)
        }
        func position(of value: Float, in range: ClosedRange<Float>) -> Double {
            return Double((value - range.lowerBound) / (range.upperBound - range.lowerBound))
        }
        switch selected {
        case .shutter: return position(of: manual.shutter ?? metered.seconds, in: limits.shutter)
        case .iso: return position(of: manual.iso ?? metered.iso, in: limits.iso)
        case .brightness: return position(of: bias, in: -2...2)
        case .whiteBalance: return position(of: manual.kelvin ?? 5500, in: CameraControls.kelvin)
        case .focus: return position(of: manual.focus ?? 0.8, in: 0...1)
        }
    }

    /// Starts over with `setup`. What its mode fixes without a value starts at the metered exposure.
    public mutating func setUp(_ setup: CameraSetup, metered: Exposure) {
        self = CameraControls()
        select(setup.mode, metered: metered)
        if let shutter = setup.shutter { manual.shutter = shutter }
        if let iso = setup.iso { manual.iso = iso }
        bias = setup.bias
        manual.kelvin = setup.kelvin
        if setup.kelvin != nil, mode == .auto, bias == 0 { selected = .whiteBalance }
    }

    private var settingOfMode: Setting {
        switch mode {
        case .auto: return .brightness
        case .shutter, .manual: return .shutter
        case .iso: return .iso
        }
    }
}
