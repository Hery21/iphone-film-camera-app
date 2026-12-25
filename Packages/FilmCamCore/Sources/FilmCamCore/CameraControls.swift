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

/// The mode dial, the control wheel, and the display that says what the wheel turns.
public struct CameraControls: Equatable {

    /// In the order they stand on the dial.
    public enum Mode: Int, Codable, CaseIterable {
        case auto, shutter, iso, manual
    }

    public enum Setting: CaseIterable {
        case shutter, iso, brightness, whiteBalance, focus
    }

    private static let kelvin: ClosedRange<Float> = 2500...10000

    public private(set) var mode = Mode.auto
    /// What the wheel turns.
    public private(set) var selected = Setting.brightness
    public private(set) var manual = ManualControls()
    /// Stops brighter or darker than metered. Always 0 in manual, where there is nothing to correct.
    public var bias: Float = 0 {
        didSet { if mode == .manual { bias = 0 } }
    }

    public init() {}

    /// To the next mode. What it fixes starts at the current exposure, so the picture does not jump.
    public mutating func turnDial(metered: Exposure) {
        mode = mode.next
        manual.shutter = mode == .shutter || mode == .manual ? metered.seconds : nil
        manual.iso = mode == .iso || mode == .manual ? metered.iso : nil
        if mode == .manual { bias = 0 }
        selected = settingOfMode
    }

    /// A tap on the display: hands the setting to the wheel. White balance and focus become manual with that, and
    /// automatic again with a second tap.
    public mutating func tap(_ setting: Setting) {
        switch setting {
        case .shutter: if manual.shutter == nil { return }
        case .iso: if manual.iso == nil { return }
        case .brightness: if mode == .manual { return }
        case .whiteBalance:
            if selected == setting {
                manual.kelvin = nil
                selected = settingOfMode
                return
            }
            manual.kelvin = manual.kelvin ?? 5500
        case .focus:
            if selected == setting {
                manual.focus = nil
                selected = settingOfMode
                return
            }
            manual.focus = manual.focus ?? 0.8
        }
        selected = setting
    }

    /// `amount` is a fraction of the setting's whole range.
    public mutating func turnWheel(by amount: Double, metered: Exposure, limits: ExposureLimits) {
        func turned(_ value: Double, in range: ClosedRange<Double>) -> Double {
            let position = ExposureMath.logSlider(value: value, lo: range.lowerBound, hi: range.upperBound)
            return ExposureMath.logValue(slider: position + amount, lo: range.lowerBound, hi: range.upperBound)
        }
        func turned(_ value: Float, in range: ClosedRange<Float>) -> Float {
            let moved = value + Float(amount) * (range.upperBound - range.lowerBound)
            return min(max(moved, range.lowerBound), range.upperBound)
        }
        switch selected {
        case .shutter: manual.shutter = turned(manual.shutter ?? metered.seconds, in: limits.shutter)
        case .iso: manual.iso = turned(manual.iso ?? metered.iso, in: limits.iso)
        case .brightness: bias = turned(bias, in: -2...2)
        case .whiteBalance: manual.kelvin = manual.kelvin.map { turned($0, in: CameraControls.kelvin) }
        case .focus: manual.focus = manual.focus.map { turned($0, in: 0...1) }
        }
    }

    /// Starts over with `setup`. What its mode fixes without a value starts at the metered exposure.
    public mutating func setUp(_ setup: CameraSetup, metered: Exposure) {
        self = CameraControls()
        while mode != setup.mode { turnDial(metered: metered) }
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
