import Foundation

/// Describes a film look. Pure data; applied by `FilmProcessor`.
public struct FilmLookParams: Codable, Equatable {
    public var name: String
    /// 1 = unchanged.
    public var contrast: Double
    /// 1 = unchanged, 0 = monochrome.
    public var saturation: Double
    /// 0...1, lifts the black point.
    public var fade: Double
    /// -1 (cool) ... 1 (warm).
    public var warmth: Double
    /// 0...1, blue shadows and golden highlights.
    public var splitTone: Double
    /// -1 (green) ... 1 (magenta).
    public var tint: Double
    /// 0...1, green shadows and magenta highlights.
    public var greenShadows: Double
    /// 0...1
    public var grain: Double
    /// 0...1
    public var vignette: Double
    /// 0...1, red glow around highlights.
    public var halation: Double
    /// 0...1, orange light at one edge.
    public var lightLeak: Double
    /// 0...1, white specks.
    public var dust: Double
    /// Name of a `.cube` file (without extension) in the app bundle. Not affected by strength.
    public var lutName: String?
    public var dateStamp: Bool

    public init(name: String,
                contrast: Double = 1,
                saturation: Double = 1,
                fade: Double = 0,
                warmth: Double = 0,
                splitTone: Double = 0,
                tint: Double = 0,
                greenShadows: Double = 0,
                grain: Double = 0,
                vignette: Double = 0,
                halation: Double = 0,
                lightLeak: Double = 0,
                dust: Double = 0,
                lutName: String? = nil,
                dateStamp: Bool = false) {
        self.name = name
        self.contrast = contrast
        self.saturation = saturation
        self.fade = fade
        self.warmth = warmth
        self.splitTone = splitTone
        self.tint = tint
        self.greenShadows = greenShadows
        self.grain = grain
        self.vignette = vignette
        self.halation = halation
        self.lightLeak = lightLeak
        self.dust = dust
        self.lutName = lutName
        self.dateStamp = dateStamp
    }

    /// True if applying this look would change nothing.
    public var isNeutral: Bool { return self == FilmLookParams(name: name) }

    /// 0 = no effect, 1 = the look as designed.
    public func scaled(by strength: Double) -> FilmLookParams {
        var look = self
        look.contrast = 1 + (contrast - 1) * strength
        look.saturation = 1 + (saturation - 1) * strength
        for path in [\FilmLookParams.fade, \.warmth, \.splitTone, \.tint, \.greenShadows, \.grain, \.vignette, \.halation,
                     \.lightLeak, \.dust] {
            look[keyPath: path] *= strength
        }
        return look
    }

    public static let original = FilmLookParams(name: "Original")

    public static let presets: [FilmLookParams] = [
        original,
        FilmLookParams(name: "Warm 400", contrast: 1.05, saturation: 1.1, fade: 0.25, warmth: 0.5, splitTone: 0.2,
                       grain: 0.35, vignette: 0.25, halation: 0.2),
        FilmLookParams(name: "Faded 70s", contrast: 0.9, saturation: 0.8, fade: 0.7, warmth: 0.6,
                       grain: 0.5, vignette: 0.4, dust: 0.4),
        FilmLookParams(name: "Cool Chrome", contrast: 1.15, saturation: 0.85, fade: 0.15, warmth: -0.5,
                       grain: 0.25, vignette: 0.2),
        FilmLookParams(name: "Disposable 98", contrast: 1.15, saturation: 1.2, fade: 0.25, warmth: 0.3, splitTone: 0.4,
                       grain: 0.55, vignette: 0.6, dateStamp: true),
        FilmLookParams(name: "Night Tungsten", contrast: 1.1, saturation: 1.1, fade: 0.2, warmth: -0.7, splitTone: 0.7,
                       grain: 0.45, vignette: 0.3, halation: 0.9),
        FilmLookParams(name: "Sun Leak", contrast: 0.95, saturation: 1.05, fade: 0.4, warmth: 0.4,
                       grain: 0.4, vignette: 0.15, halation: 0.3, lightLeak: 0.8, dust: 0.3),
        FilmLookParams(name: "Vivid Slide", contrast: 1.25, saturation: 1.3, warmth: 0.1, splitTone: 0.1,
                       grain: 0.1, vignette: 0.15),
        FilmLookParams(name: "Mono 400", contrast: 1.25, saturation: 0, fade: 0.1, grain: 0.6, vignette: 0.3),

        // Set by eye after the general character of well-known films, not measured from them.
        FilmLookParams(name: "Classic Neg", contrast: 1.2, saturation: 0.8, splitTone: 0.35, greenShadows: 0.45,
                       grain: 0.3, vignette: 0.1),
        FilmLookParams(name: "Nostalgic Neg", contrast: 0.98, saturation: 1.05, fade: 0.2, warmth: 0.5, splitTone: 0.3,
                       tint: 0.15, grain: 0.2),
        FilmLookParams(name: "Green 200", contrast: 1.08, saturation: 1.1, fade: 0.1, warmth: 0.1, tint: -0.35,
                       greenShadows: 0.3, grain: 0.4, vignette: 0.1),
        FilmLookParams(name: "Classic Chrome", contrast: 1.15, saturation: 0.65, warmth: 0.1, splitTone: 0.1,
                       tint: -0.1, grain: 0.15),
        FilmLookParams(name: "Vivid 100F", contrast: 1.18, saturation: 1.4, warmth: -0.1, tint: 0.25, grain: 0.05),
        FilmLookParams(name: "Bleach Bypass", contrast: 1.4, saturation: 0.35, warmth: -0.1, grain: 0.45,
                       vignette: 0.2),
        FilmLookParams(name: "Pro Neg", contrast: 0.92, saturation: 0.85, fade: 0.1, tint: 0.05, grain: 0.1),
        FilmLookParams(name: "Gold 200", contrast: 1.08, saturation: 1.15, fade: 0.15, warmth: 0.85, splitTone: 0.1,
                       grain: 0.35, vignette: 0.15, halation: 0.15),
        FilmLookParams(name: "Cine 500T", contrast: 0.95, saturation: 0.9, fade: 0.3, warmth: -0.5, splitTone: 0.4,
                       greenShadows: 0.35, grain: 0.35, halation: 0.3)
    ]

    /// What the film is good for, in a few words that fit its label.
    public var blurb: String {
        let blurbs = [
            "Original": "as you see it", "Warm 400": "golden days", "Faded 70s": "old memories",
            "Cool Chrome": "cool and crisp", "Disposable 98": "parties", "Night Tungsten": "night and lamps",
            "Sun Leak": "summer light", "Vivid Slide": "bold colour", "Mono 400": "black and white",
            "Classic Neg": "moody streets", "Nostalgic Neg": "soft amber", "Green 200": "parks and trees",
            "Classic Chrome": "documentary", "Vivid 100F": "landscapes", "Bleach Bypass": "harsh, grey",
            "Pro Neg": "faces", "Gold 200": "sunny days", "Cine 500T": "city nights"
        ]
        return blurbs[name] ?? ""
    }

    /// The preset with that name, or Original.
    public static func named(_ name: String) -> FilmLookParams {
        return presets.first { $0.name == name } ?? original
    }
}
