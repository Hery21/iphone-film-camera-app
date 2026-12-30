import Foundation

/// Settings to start from, for a lesson or a situation. nil leaves the user's own choice.
public struct CameraSetup: Equatable {
    public var mode: CameraControls.Mode
    public var shutter: Double?
    public var iso: Double?
    public var bias: Float
    public var kelvin: Float?
    public var lookName: String?
    public var showsGrid: Bool?
    public var flash: FlashMode?
    public var timer: SelfTimer?
    /// nil leaves the camera that is in use.
    public var frontCamera: Bool?

    public init(mode: CameraControls.Mode = .auto, shutter: Double? = nil, iso: Double? = nil, bias: Float = 0,
                kelvin: Float? = nil, lookName: String? = nil, showsGrid: Bool? = nil, flash: FlashMode? = nil,
                timer: SelfTimer? = nil, frontCamera: Bool? = nil) {
        self.mode = mode
        self.shutter = shutter
        self.iso = iso
        self.bias = bias
        self.kelvin = kelvin
        self.lookName = lookName
        self.showsGrid = showsGrid
        self.flash = flash
        self.timer = timer
        self.frontCamera = frontCamera
    }

    public var summary: String {
        var dial = ["AUTO", "S", "ISO", "M"][mode.rawValue]
        if let shutter = shutter { dial += " " + ExposureMath.shutterLabel(shutter) }
        if let iso = iso { dial += " \(Int(iso))" }
        let parts: [String?] = [
            frontCamera == true ? "Front camera" : nil,
            dial,
            bias == 0 ? nil : ExposureControl.biasLabel(bias),
            kelvin.map { "\(Int($0)) K" },
            flash == .on ? "Flash" : nil,
            timer.flatMap { $0 == .off ? nil : "Timer \($0.rawValue) s" },
            showsGrid == true ? "Grid" : nil,
            lookName
        ]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}

public extension CameraSettings {
    mutating func setUp(_ setup: CameraSetup) {
        if let name = setup.lookName, name != lookName {
            lookName = name
            lookStrength = 1
        }
        showsGrid = setup.showsGrid ?? showsGrid
        flash = setup.flash ?? flash
        timer = setup.timer ?? timer
    }
}
