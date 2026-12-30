import Foundation

/// An answer to "I am here, what do I set?". Starting points, to adjust by eye.
public struct Situation {

    public enum Group: CaseIterable {
        case people, selfies, scenery, other

        public var title: String {
            switch self {
            case .people: return "People"
            case .selfies: return "Selfies"
            case .scenery: return "Scenery"
            case .other: return "Everything else"
            }
        }
    }

    public let group: Group
    public let name: String
    public let setup: CameraSetup
    /// The animated example, see art/demos.py.
    public let demo: String
    public let tip: String

    private init(_ group: Group, _ name: String, setup: CameraSetup, demo: String, tip: String) {
        var setup = setup
        setup.frontCamera = group == .selfies
        self.group = group
        self.name = name
        self.setup = setup
        self.demo = demo
        self.tip = tip
    }

    public static func all(in group: Group) -> [Situation] {
        return all.filter { $0.group == group }
    }

    public static let all = [
        Situation(.people, "Portrait outside", setup: CameraSetup(bias: 0.3, lookName: "Pro Neg"),
                  demo: "portrait",
                  tip: "Shade is kinder than sun. Tap the nearer eye. Two steps back and a calm background look "
                      + "better than close with a wide lens, which makes noses big."),
        Situation(.people, "Portrait by a window",
                  setup: CameraSetup(bias: 0.3, lookName: "Pro Neg", flash: .off),
                  demo: "window",
                  tip: "Turn them a quarter towards the window, lamps off. You stand beside the window, not in front of it. "
                      + "Eyes should catch a spot of light. Fill the frame from the chest up, at their eye height."),
        Situation(.people, "Group photo",
                  setup: CameraSetup(lookName: "Gold 200", showsGrid: true, timer: .three),
                  demo: "group",
                  tip: "Faces at the same distance are all sharp: a gentle curve, not two deep rows. Tap a face in the middle. "
                      + "Leave room at the sides and take five: somebody always blinks."),
        Situation(.people, "Person with a view",
                  setup: CameraSetup(bias: -0.3, lookName: "Warm 400", showsGrid: true),
                  demo: "place",
                  tip: "Bring them near you, one or two steps away, and put them on a third line; the view fills the rest. "
                      + "Tap the face. Do not stand them far off and tiny, or cut at the knees or ankles."),
        Situation(.people, "Face against the light", setup: CameraSetup(bias: 1, lookName: "Pro Neg"),
                  demo: "backlit",
                  tip: "Tap the face. The sky may turn white, and that is fine. Hair gets a bright rim."),
        Situation(.people, "Children, pets, sport",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 500, lookName: "Gold 200"),
                  demo: "freeze",
                  tip: "Go outside or to a window: fast needs light. Go down to their eye level and take many."),
        Situation(.people, "Party", setup: CameraSetup(lookName: "Disposable 98", flash: .on),
                  demo: "flash",
                  tip: "One to two metres away: closer is too bright, farther stays dark. Red eyes? Turn a lamp on."),
        Situation(.selfies, "Everyday selfie",
                  setup: CameraSetup(bias: 0.3, lookName: "Pro Neg", flash: .off, frontCamera: true),
                  demo: "selfie",
                  tip: "Face a window or open shade, never with the sun behind you. Hold the phone a little above your eyes, "
                      + "at arm's length, and turn your face slightly. Look at the lens, not at yourself. Tap your face."),
        Situation(.selfies, "Selfie with friends",
                  setup: CameraSetup(lookName: "Warm 400", flash: .off, timer: .three, frontCamera: true),
                  demo: "friends",
                  tip: "Longest arm holds the phone, the others lean in behind, heads close and at different heights. "
                      + "Start the timer, then everybody looks at the lens. Turn the phone sideways for more than three."),
        Situation(.selfies, "Selfie with a view",
                  setup: CameraSetup(lookName: "Vivid 100F", showsGrid: true, flash: .off, frontCamera: true),
                  demo: "selfieview",
                  tip: "Turn so the sun lights your face from the side. Put yourself in a lower corner and leave the view "
                      + "the rest of the picture. Stretch your arm out, phone level."),
        Situation(.selfies, "Selfie at night",
                  setup: CameraSetup(bias: 0.3, lookName: "Cine 500T", flash: .off, frontCamera: true),
                  demo: "selfienight",
                  tip: "The front camera needs light on your face: stand by a shop window or a lamp and face it. Hold still, "
                      + "both elbows in. Without that light, ask somebody to take it with the back camera."),
        Situation(.scenery, "Landscape", setup: CameraSetup(bias: -0.3, lookName: "Vivid 100F", showsGrid: true),
                  demo: "horizon",
                  tip: "Something in the foreground gives depth. Keep the horizon level and off the middle. Early "
                      + "and late light is best."),
        Situation(.scenery, "Sunset", setup: CameraSetup(bias: -1, kelvin: 5500, lookName: "Nostalgic Neg"),
                  demo: "sunset",
                  tip: "AUTO would brighten it and take the orange away. Wait: the best colours often come ten "
                      + "minutes after the sun is gone."),
        Situation(.scenery, "Trees and parks",
                  setup: CameraSetup(lookName: "Green 200", showsGrid: true),
                  demo: "woods",
                  tip: "Shoot with the sun to one side. Find one thing to be the subject: a path, a bench, one tree. "
                      + "A person small in the picture shows how large the place is."),
        Situation(.scenery, "Snow and beach", setup: CameraSetup(bias: 1, lookName: "Classic Chrome"),
                  demo: "snow",
                  tip: "The meter makes white grey, so add light. If the sky loses all blue, go back a little."),
        Situation(.scenery, "Street by day",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 250, lookName: "Classic Chrome"),
                  demo: "walker",
                  tip: "Find the light and the background first, then wait for somebody to walk into it."),
        Situation(.scenery, "Street at night",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 30, lookName: "Cine 500T", flash: .off),
                  demo: "nightstreet",
                  tip: "Lean on a wall and breathe out. Shop windows and wet streets bring the light you need."),
        Situation(.other, "Silhouette", setup: CameraSetup(bias: -2, lookName: "Classic Neg"),
                  demo: "silhouette",
                  tip: "Subject before a bright sky, you in the shade. It needs a clear outline: a profile, arms "
                      + "away from the body."),
        Situation(.other, "Concert",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 125, bias: -0.7, lookName: "Cine 500T", flash: .off),
                  demo: "concert",
                  tip: "Tap the lit face and wait for a bright moment. No flash: it only lights the heads before you."),
        Situation(.other, "Food", setup: CameraSetup(bias: 0.3, lookName: "Gold 200", flash: .off),
                  demo: "food",
                  tip: "Beside a window, room lamps off. Straight from above, or low from the side. If white plates "
                      + "look yellow, tap WHITE under ☰ and turn it down."),
        Situation(.other, "Flowing water, light trails",
                  setup: CameraSetup(mode: .shutter, shutter: 1.0 / 3, lookName: "Green 200", timer: .three),
                  demo: "water",
                  tip: "Only at dusk or in deep shade; by day it is too bright for so long a time. Put the phone "
                      + "down firmly. The timer keeps your finger from shaking it."),
        Situation(.other, "Buildings and documents", setup: CameraSetup(lookName: "Original", showsGrid: true, flash: .off),
                  demo: "keystone",
                  tip: "Hold the phone parallel to the wall or paper, or its lines will lean. Step back and zoom "
                      + "rather than tilt.")
    ]
}
