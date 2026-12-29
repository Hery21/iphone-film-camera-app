import Foundation

/// What a control of the camera, or an ingredient of a film, does to the picture.
public struct Feature {
    public let name: String
    /// The animated example, see art/demos.py.
    public let demo: String
    public let isFilmEffect: Bool
    public let text: String

    private init(_ name: String, demo: String, isFilmEffect: Bool = false, _ text: String) {
        self.name = name
        self.demo = demo
        self.isFilmEffect = isFilmEffect
        self.text = text
    }

    public static let all = [
        Feature("Brightness", demo: "brightness",
                "Open Adjust, choose LIGHT and move the ruler, or drag up and down on the picture. Each step is twice or half the light. "
                    + "Too bright and the sky turns white for good; too dark and the shadows close."),
        Feature("Shutter", demo: "shutter",
                "Open Adjust, tap S, then move the ruler. A short time freezes movement, a long one blurs it. Short times need "
                    + "much light."),
        Feature("ISO", demo: "iso",
                "Open Adjust, tap ISO, then move the ruler. Higher ISO makes dark places bright enough, at the price of grain "
                    + "and weaker colours."),
        Feature("Shutter and ISO together", demo: "triangle",
                "Open Adjust and tap M. Half the time with twice the ISO is equally bright, but it looks different: grainy and "
                    + "sharp, or clean and blurred."),
        Feature("White balance", demo: "balance",
                "Open Adjust, tap WHITE, then move the ruler. Low numbers cool the picture, high ones warm it. Auto beside the ruler "
                    + "makes it automatic."),
        Feature("Focus", demo: "focus",
                "Tap the picture where it should be sharp. Hold to lock. Or tap FOCUS under Adjust and use the "
                    + "ruler. The blur is strongest when something is very close."),
        Feature("Zoom", demo: "zoom",
                "Pinch the picture. This phone has one lens, so zoom only cuts out the middle and enlarges it. "
                    + "Walking closer is better."),
        Feature("Flash", demo: "flash",
                "The flash at the top right: off, automatic, on. It reaches two or three metres; what is behind stays dark."),
        Feature("Shape", demo: "shape",
                "Shape, under Adjust. 4:3 uses the whole sensor, 1:1 suits calm, centred pictures, 16:9 looks like a film."),
        Feature("Grid and level", demo: "level",
                "Grid, under Adjust. Put things on the lines. The line in the middle follows the horizon and lights up "
                    + "when the phone is straight."),
        Feature("Film", demo: "film",
                "The cartridge above the modes: arrows step through, a tap opens the drawer. Each film has its own colours, contrast and grain. You can still "
                    + "change it later in the review."),
        Feature("Film strength", demo: "strength",
                "The slider under the drawer of films, from no effect to the full film."),
        Feature("Grain", demo: "grain", isFilmEffect: true,
                "Fine texture, as in real film. Strongest in Mono 400 and Disposable 98."),
        Feature("Glow", demo: "glow", isFilmEffect: true,
                "A red halo around bright lights, called halation. Strongest in Night Tungsten; also in Cine 500T."),
        Feature("Light leak", demo: "leak", isFilmEffect: true,
                "Orange light at one edge, as if the camera's back did not close well. In Sun Leak."),
        Feature("Dark corners", demo: "vignette", isFilmEffect: true,
                "Simple lenses are darker at the edges. It leads the eye to the middle. Strongest in Disposable 98."),
        Feature("Dust", demo: "dust", isFilmEffect: true,
                "White specks and hairs, as on an old scan. In Faded 70s and Sun Leak."),
        Feature("Fade", demo: "fade", isFilmEffect: true,
                "Black turns dark grey, like a print that hung in the sun. Strongest in Faded 70s.")
    ]
}
