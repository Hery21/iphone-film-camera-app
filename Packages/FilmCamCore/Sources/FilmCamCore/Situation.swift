import Foundation

/// An answer to "I am here, what do I set?". Starting points, to adjust by eye.
public struct Situation {
    public let name: String
    public let setup: CameraSetup
    /// The animated example, see art/demos.py.
    public let demo: String
    public let tip: String

    public static let all = [
        Situation(name: "Portrait outside", setup: CameraSetup(bias: 0.3, lookName: "Pro Neg"),
                  demo: "light",
                  tip: "Shade is kinder than sun. Tap the nearer eye. Two steps back and a calm background look "
                      + "better than close with a wide lens, which makes noses big."),
        Situation(name: "Children, pets, sport",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 500, lookName: "Gold 200"),
                  demo: "shutter",
                  tip: "Go outside or to a window: fast needs light. Go down to their eye level and take many."),
        Situation(name: "Landscape", setup: CameraSetup(bias: -0.3, lookName: "Vivid 100F", showsGrid: true),
                  demo: "layers",
                  tip: "Something in the foreground gives depth. Keep the horizon level and off the middle. Early "
                      + "and late light is best."),
        Situation(name: "Sunset", setup: CameraSetup(bias: -1, kelvin: 5500, lookName: "Nostalgic Neg"),
                  demo: "hours",
                  tip: "AUTO would brighten it and take the orange away. Wait: the best colours often come ten "
                      + "minutes after the sun is gone."),
        Situation(name: "Silhouette", setup: CameraSetup(bias: -2, lookName: "Classic Neg"),
                  demo: "light",
                  tip: "Subject before a bright sky, you in the shade. It needs a clear outline: a profile, arms "
                      + "away from the body."),
        Situation(name: "Face against the light", setup: CameraSetup(bias: 1, lookName: "Pro Neg"),
                  demo: "light",
                  tip: "Tap the face. The sky may turn white, and that is fine. Hair gets a bright rim."),
        Situation(name: "Snow and beach", setup: CameraSetup(bias: 1, lookName: "Classic Chrome"),
                  demo: "snow",
                  tip: "The meter makes white grey, so add light. If the sky loses all blue, go back a little."),
        Situation(name: "Street by day",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 250, lookName: "Classic Chrome"),
                  demo: "story",
                  tip: "Find the light and the background first, then wait for somebody to walk into it."),
        Situation(name: "Street at night",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 30, lookName: "Cine 500T", flash: .off),
                  demo: "glow",
                  tip: "Lean on a wall and breathe out. Shop windows and wet streets bring the light you need."),
        Situation(name: "Concert",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 125, bias: -0.7, lookName: "Cine 500T", flash: .off),
                  demo: "iso",
                  tip: "Tap the lit face and wait for a bright moment. No flash: it only lights the heads before you."),
        Situation(name: "Food", setup: CameraSetup(bias: 0.3, lookName: "Gold 200", flash: .off),
                  demo: "balance",
                  tip: "Beside a window, room lamps off. Straight from above, or low from the side. If white plates "
                      + "look yellow, tap WHITE under Adjust and turn it down."),
        Situation(name: "Flowing water, light trails",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 3, lookName: "Green 200", timer: .three),
                  demo: "shutter",
                  tip: "Only at dusk or in deep shade; by day it is too bright for so long a time. Put the phone "
                      + "down firmly. The timer keeps your finger from shaking it."),
        Situation(name: "Party", setup: CameraSetup(lookName: "Disposable 98", flash: .on),
                  demo: "flash",
                  tip: "One to two metres away: closer is too bright, farther stays dark. Red eyes? Turn a lamp on."),
        Situation(name: "Buildings and documents", setup: CameraSetup(lookName: "Original", showsGrid: true, flash: .off),
                  demo: "level",
                  tip: "Hold the phone parallel to the wall or paper, or its lines will lean. Step back and zoom "
                      + "rather than tilt.")
    ]
}
