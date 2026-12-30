import Foundation

/// The packaging of a film: every film has its own colours, pattern, speed and kind, as boxes on a shelf do.
/// These are FilmCam's own designs, not those of any maker.
public struct FilmLabel: Equatable {

    public enum Pattern: String {
        case plain, bands, sunburst, diagonal, dots, rings, waves, checker, leak, bars, halves, grid, arch
        case triangles, steps, frames, slash, stars
    }

    /// Colours as 0xRRGGBB.
    public let base: UInt32
    public let ink: UInt32
    public let accent: UInt32
    public let pattern: Pattern
    public let speed: String
    public let kind: String

    init(_ base: UInt32, _ ink: UInt32, _ accent: UInt32, _ pattern: Pattern, _ speed: String, _ kind: String) {
        self.base = base
        self.ink = ink
        self.accent = accent
        self.pattern = pattern
        self.speed = speed
        self.kind = kind
    }

    /// How far apart two colours are in brightness, from 1 to 21, as the web's accessibility rules count it.
    public static func contrast(_ first: UInt32, _ second: UInt32) -> Double {
        func luminance(_ color: UInt32) -> Double {
            let parts = [16, 8, 0].map { shift -> Double in
                let value = Double((color >> UInt32(shift)) & 0xFF) / 255
                return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        let a = luminance(first), b = luminance(second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

extension FilmLookParams {

    public var label: FilmLabel {
        let labels: [String: FilmLabel] = [
            "Original": FilmLabel(0xEFE8D9, 0x1C1A17, 0x8D877C, .plain, "—", "NO FILM"),
            "Warm 400": FilmLabel(0xF29A2E, 0x241405, 0xC4391D, .sunburst, "400", "COLOUR"),
            "Faded 70s": FilmLabel(0xD9B98A, 0x3D2614, 0xA65A2E, .arch, "100", "COLOUR"),
            "Cool Chrome": FilmLabel(0xA9CFDD, 0x0E2A36, 0x2E6F8E, .diagonal, "100", "SLIDE"),
            "Disposable 98": FilmLabel(0xD6247F, 0xFFFFFF, 0x2FD0C4, .triangles, "800", "FLASH"),
            "Night Tungsten": FilmLabel(0x1B2345, 0xF4EFD8, 0xF2C14E, .stars, "800", "TUNGSTEN"),
            "Sun Leak": FilmLabel(0xFFD35C, 0x3A1B05, 0xF0572B, .leak, "200", "COLOUR"),
            "Vivid Slide": FilmLabel(0x5B2A86, 0xFFFFFF, 0xFF5A36, .slash, "50", "SLIDE"),
            "Mono 400": FilmLabel(0x161616, 0xF5F5F5, 0x8A8A8A, .checker, "400", "B & W"),
            "Classic Neg": FilmLabel(0x1F5C52, 0xF2EBDD, 0xE0A33B, .bands, "200", "NEGATIVE"),
            "Nostalgic Neg": FilmLabel(0x8C4A1F, 0xFFF1DC, 0xE8B06A, .rings, "160", "NEGATIVE"),
            "Green 200": FilmLabel(0x2F6B2F, 0xFFFFFF, 0xB7D84B, .waves, "200", "COLOUR"),
            "Classic Chrome": FilmLabel(0xB9B4A8, 0x1C1A17, 0x6B4E3D, .frames, "125", "SLIDE"),
            "Vivid 100F": FilmLabel(0x8E1538, 0xFFFFFF, 0x2FA36B, .halves, "100", "SLIDE"),
            "Bleach Bypass": FilmLabel(0x5A5E5C, 0xFFFFFF, 0xC9CCC9, .bars, "250", "CINEMA"),
            "Pro Neg": FilmLabel(0xEBC9B4, 0x3A2018, 0xB56A55, .dots, "160", "PORTRAIT"),
            "Gold 200": FilmLabel(0xC89B2C, 0x1E1405, 0x6E1F12, .steps, "200", "COLOUR"),
            "Cine 500T": FilmLabel(0x0B4F6C, 0xFFFFFF, 0xFF7A45, .grid, "500", "CINEMA")
        ]
        return labels[name] ?? FilmLabel(0xEFE8D9, 0x1C1A17, 0x8D877C, .plain, "—", "FILM")
    }
}
