import Foundation

/// Describes a film look. Pure data; applied by `FilmProcessor` in the app target.
public struct FilmLookParams: Codable, Equatable {
    public var name: String
    /// 1.0 = unchanged.
    public var contrast: Double
    /// 1.0 = unchanged, 0 = monochrome.
    public var saturation: Double
    /// 0...1, lifts the black point.
    public var fade: Double
    /// -1 (cool) ... 1 (warm).
    public var warmth: Double
    /// 0...1
    public var grain: Double
    /// 0...1
    public var vignette: Double
    /// Name of a `.cube` file (without extension) in the app bundle.
    public var lutName: String?
    public var dateStamp: Bool

    public init(name: String,
                contrast: Double = 1,
                saturation: Double = 1,
                fade: Double = 0,
                warmth: Double = 0,
                grain: Double = 0,
                vignette: Double = 0,
                lutName: String? = nil,
                dateStamp: Bool = false) {
        self.name = name
        self.contrast = contrast
        self.saturation = saturation
        self.fade = fade
        self.warmth = warmth
        self.grain = grain
        self.vignette = vignette
        self.lutName = lutName
        self.dateStamp = dateStamp
    }

    /// True if applying this look would change nothing.
    public var isNeutral: Bool {
        return contrast == 1 && saturation == 1 && fade == 0 && warmth == 0
            && grain == 0 && vignette == 0 && lutName == nil && !dateStamp
    }

    public static let original = FilmLookParams(name: "Original")

    public static let presets: [FilmLookParams] = [
        original,
        FilmLookParams(name: "Warm 400", contrast: 1.05, saturation: 1.1, fade: 0.25,
                       warmth: 0.5, grain: 0.35, vignette: 0.25),
        FilmLookParams(name: "Faded 70s", contrast: 0.9, saturation: 0.85, fade: 0.6,
                       warmth: 0.35, grain: 0.5, vignette: 0.4),
        FilmLookParams(name: "Cool Chrome", contrast: 1.15, saturation: 0.9, fade: 0.15,
                       warmth: -0.5, grain: 0.25, vignette: 0.2),
        FilmLookParams(name: "Disposable 98", contrast: 1.1, saturation: 1.15, fade: 0.2,
                       warmth: 0.3, grain: 0.55, vignette: 0.45, dateStamp: true),
        FilmLookParams(name: "Mono 400", contrast: 1.25, saturation: 0, fade: 0.1,
                       grain: 0.6, vignette: 0.3)
    ]
}
