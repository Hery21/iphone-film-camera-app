#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public extension Lesson {

    /// Difference in stops.
    private static func stops(_ a: Double, _ b: Double) -> Double { return abs(log2(a / b)) }

    static let all: [Lesson] = see + time + exposure + color + story + people

    private static let see = [
        Lesson(number: 1, level: .see, title: "Fill the frame",
               idea: "Most photos get better one step closer. What is not part of the picture's subject distracts "
                   + "from it. Hold the phone with both hands, elbows against your body, and move your feet "
                   + "rather than zooming: zoom only cuts the picture and loses detail.",
               setup: CameraSetup(),
               steps: [Step("Photograph one object from where you stand"),
                       Step("The same object, two steps closer"),
                       Step("Closer still, until it fills the picture")],
               question: "In which photo do you see at once what it is about?",
               answer: "Usually the second or third. If the closest one is blurred, you were nearer than the lens "
                   + "can focus: that is about a hand's width."),
        Lesson(number: 2, level: .see, title: "Focus is a choice",
               idea: "The camera does not know what matters to you. Tap it. The nearer the thing you focus on, the "
                   + "softer the background becomes. On a phone this shows only at close distance.",
               setup: CameraSetup(),
               steps: [Step("Put something a hand's width away and tap it") { shot, _ in shot.focus != nil },
                       Step("Same view: now tap the background") { shot, before in
                           guard let new = shot.focus, let old = before.last?.focus else { return false }
                           return hypot(new.x - old.x, new.y - old.y) > 0.15
                       }],
               question: "Where does your eye go first in each photo?",
               answer: "To what is sharp. Focus tells the viewer where to look."),
        Lesson(number: 3, level: .see, title: "Thirds and a straight horizon",
               idea: "A subject in the exact middle often looks static. Put it on one of the grid's lines, or where "
                   + "two of them cross, and leave room in the direction it looks or moves. Tilted horizons look "
                   + "like mistakes unless they are strong and on purpose.",
               setup: CameraSetup(showsGrid: true),
               steps: [Step("Subject on a grid line, level lit up in orange") { shot, _ in
                   shot.showsGrid && abs(shot.tilt ?? 90) <= 1.5
               }],
               question: "Imagine the subject in the middle. Which is calmer, which has more tension?",
               answer: "The middle is calm and formal, good for symmetry. Off-centre leads the eye through the picture."),
        Lesson(number: 4, level: .see, title: "Brighter or darker",
               idea: "AUTO makes every picture medium bright. Often that is not what you see or feel. In AUTO the "
                   + "ruler under ☰ changes the brightness: one step on the meter is one stop, twice or half the light.",
               setup: CameraSetup(),
               steps: [Step("Tap ☰, LIGHT, and drag to about -1") { shot, _ in abs(shot.bias + 1) <= 0.4 },
                       Step("The same photo at 0") { shot, _ in abs(shot.bias) <= 0.3 },
                       Step("The same photo at about +1") { shot, _ in abs(shot.bias - 1) <= 0.4 }],
               question: "Which one feels like the place, and where is detail lost?",
               answer: "Dark: rich colours, shadows go black. Bright: friendly, light parts go white. White that is "
                   + "lost cannot be brought back, so when in doubt go darker."),
        Lesson(number: 5, level: .see, title: "Where the light comes from",
               idea: "Light makes the picture, not the camera. From the front it is flat, from the side it shows "
                   + "shape and texture, from behind it draws an outline. A window is the best lamp there is.",
               setup: CameraSetup(),
               steps: [Step("A face or object with the window behind you"),
                       Step("The same with the window at its side"),
                       Step("The same with the window behind it")],
               question: "Which photo shows the shape best?",
               answer: "Light from the side. From behind it is the most dramatic, but the front gets dark: "
                   + "tap the face or move the ruler up.")
    ]

    private static let time = [
        Lesson(number: 6, level: .time, title: "Freeze",
               idea: "On S you choose how long light comes in; the camera picks the ISO. A short time stops "
                   + "movement: 1/250 for people walking, 1/500 for children and dogs, 1/1000 for sport and "
                   + "splashes. Short times need much light, so go outside.",
               setup: CameraSetup(mode: .shutter, shutter: 1.0 / 500),
               steps: [Step("Something that moves, at 1/500 or faster") { shot, _ in
                   shot.exposure.seconds <= 1.0 / 490
               }],
               question: "Look at hands, feet or drops: are they sharp?",
               answer: "If not, go faster still. If the photo is dark or grainy, there was too little light for that time."),
        Lesson(number: 7, level: .time, title: "Blur",
               idea: "A long time lets movement leave a trace, and the photo shows speed. The rest must stay still, "
                   + "so lean the phone on something.",
               setup: CameraSetup(mode: .shutter, shutter: 1.0 / 15),
               steps: [Step("The same movement at 1/15 or slower") { shot, _ in shot.exposure.seconds >= 1.0 / 20 }],
               question: "Compare it with the frozen one. Which tells more about the movement?",
               answer: "Blur shows that something moves, freezing shows how it looks. If everything is blurred, "
                   + "the phone moved."),
        Lesson(number: 8, level: .time, title: "Your own shake",
               idea: "Nobody holds still. The slower the shutter, the more your own movement shows. Find your limit "
                   + "once, and you know it for good. Breathe out, then press gently, or use the timer.",
               setup: CameraSetup(mode: .shutter, shutter: 1.0 / 60),
               steps: [1.0 / 60, 1.0 / 30, 1.0 / 15, 1.0 / 8].map { seconds in
                   Step("Something still, held by hand, at \(ExposureMath.shutterLabel(seconds))") { shot, _ in
                       stops(shot.exposure.seconds, seconds) <= 0.4
                   }
               },
               question: "Which is the slowest one that is still sharp when you look closely?",
               answer: "That is your limit. For anything slower, lean on a wall or put the phone down."),
        Lesson(number: 9, level: .time, title: "Panning",
               idea: "Follow something that passes you and press while you keep turning. It stays fairly sharp, and "
                   + "the background becomes streaks. It takes many tries: one in ten is good.",
               setup: CameraSetup(mode: .shutter, shutter: 1.0 / 30),
               steps: [Step("Follow a bike or car, at about 1/30") { shot, _ in
                   stops(shot.exposure.seconds, 1.0 / 30) <= 0.7
               }],
               question: "Is the subject sharper than the background?",
               answer: "If both are blurred, turn at its speed and keep turning after the click. If neither is, "
                   + "use a slower shutter.")
    ]

    private static let exposure = [
        Lesson(number: 10, level: .exposure, title: "What ISO costs",
               idea: "ISO amplifies the light the sensor caught. It lets you photograph in the dark, but it "
                   + "amplifies noise too. Low ISO is clean; high ISO is grainy, with weaker colours.",
               setup: CameraSetup(mode: .iso, iso: 50),
               steps: [Step("A dim room, ISO as low as it goes. Rest the phone!") { shot, _ in
                           shot.exposure.iso <= 80
                       },
                       Step("The same with ISO at least 8 times higher") { shot, before in
                           shot.exposure.iso >= (before.last?.exposure.iso ?? .infinity) * 7.5
                       }],
               question: "Look closely at a dark, even area. What is different?",
               answer: "The high ISO is grainy. But a grainy photo is better than a blurred one: raise ISO before "
                   + "you accept shake."),
        Lesson(number: 11, level: .exposure, title: "The exposure triangle",
               idea: "Three things make a photo bright: time, ISO and aperture, the size of the lens opening. "
                   + "Halve one and double another, and the brightness stays. Your phone's aperture is fixed at a "
                   + "wide f/2.2. On bigger cameras a wide one also blurs the background, and a small one (f/11) "
                   + "makes everything sharp. Here you trade time against ISO.",
               setup: CameraSetup(mode: .manual),
               steps: [Step("M: a photo with the pointer in the middle") { shot, _ in shot.mode == .manual },
                       Step("Just as bright, shutter 4 times longer or shorter") { shot, before in
                           guard let first = before.last?.exposure else { return false }
                           let new = shot.exposure
                           return shot.mode == .manual && stops(new.seconds, first.seconds) >= 1.8
                               && stops(new.seconds * new.iso, first.seconds * first.iso) <= 0.5
                       }],
               question: "Both are equally bright. What is different?",
               answer: "The slow one shows movement and is cleaner, the fast one freezes and is grainier. "
                   + "Choosing between them is what photographers do all day."),
        Lesson(number: 12, level: .exposure, title: "Reading the meter",
               idea: "In M nobody corrects for you. The pointer on the display shows how far you are from what the "
                   + "camera thinks is right: left is too dark, right is too bright.",
               setup: CameraSetup(mode: .manual),
               steps: [Step("M: turn until the pointer is in the middle") { shot, _ in
                           shot.mode == .manual && abs(shot.meterError) <= 0.5
                       },
                       Step("Now one step to the left, on purpose") { shot, _ in
                           shot.mode == .manual && (-1.6 ... -0.5).contains(shot.meterError)
                       }],
               question: "Is the one in the middle the better photo?",
               answer: "Not always. The meter only measures; the decision is yours. Evenings and strong colours "
                   + "often look better a step darker."),
        Lesson(number: 13, level: .exposure, title: "When the meter is wrong",
               idea: "The meter expects the world to be medium grey. It turns a white wall grey and a black coat "
                   + "grey as well. White needs plus, black needs minus. That sounds backwards until you try it.",
               setup: CameraSetup(),
               steps: [Step("Something white that fills the picture, at +0.7 or more") { shot, _ in shot.bias >= 0.6 },
                       Step("Something black that fills the picture, at -0.7 or less") { shot, _ in shot.bias <= -0.6 }],
               question: "Is white white now, and black black?",
               answer: "Then you were smarter than the meter. Remember it for snow, beaches, weddings and concerts.")
    ]

    private static let color = [
        Lesson(number: 14, level: .color, title: "White balance",
               idea: "Candles are orange, shade is blue; your eyes correct that, a camera has to be told. You set "
                   + "the colour of the light in kelvin. A low number cools the picture, a high one warms it.",
               setup: CameraSetup(kelvin: 3000),
               steps: [Step("One scene at about 3000 K") { shot, _ in (shot.kelvin ?? .infinity) <= 3500 },
                       Step("The same at about 5500 K") { shot, _ in (4800...6200).contains(shot.kelvin ?? 0) },
                       Step("The same at 7500 K or more") { shot, _ in (shot.kelvin ?? 0) >= 7400 }],
               question: "Which is correct, and which do you like most?",
               answer: "Correct is where white looks white. The best one may be another: warm feels like evening, "
                   + "cool like early morning."),
        Lesson(number: 15, level: .color, title: "Choosing a film",
               idea: "A film is a decision about mood, made before you press. Soft films suit faces, strong ones "
                   + "landscapes, pale ones memories. Good photographers stay with one for a while.",
               setup: CameraSetup(lookName: "Gold 200"),
               steps: [Step("One scene with any film") { shot, _ in shot.lookName != FilmLookParams.original.name },
                       Step("The same with another film") { shot, before in isNewFilm(shot, before) },
                       Step("And with a third one") { shot, before in isNewFilm(shot, before) }],
               question: "Give each photo a one-word title. Did the film change it?",
               answer: "If the word changed, the film did its work. If not, the simplest one is enough."),
        Lesson(number: 16, level: .color, title: "Black and white",
               idea: "Without colour only light, shape and texture are left. Red and green may turn into the same "
                   + "grey. Look for strong shadows, patterns, faces and weather.",
               setup: CameraSetup(lookName: "Mono 400"),
               steps: [Step("Hard light and a clear shape, on Mono 400") { shot, _ in shot.lookName == "Mono 400" }],
               question: "Would it be better in colour?",
               answer: "Open it in the review and compare. If you miss the colour, colour was the subject."),
        Lesson(number: 17, level: .color, title: "Golden and blue hour",
               idea: "The hour before sunset is warm and soft with long shadows. The half hour after it is blue and "
                   + "even, and lamps glow. The same place at noon is hard and pale.",
               setup: CameraSetup(kelvin: 5500),
               steps: [Step("A place outside shortly before sunset"),
                       Step("The same place at least 20 minutes later") { shot, before in
                           shot.date.timeIntervalSince(before.last?.date ?? shot.date) >= 20 * 60
                       }],
               question: "Which one would you hang on the wall?",
               answer: "Whichever it is: time of day changes a picture more than any setting.")
    ]

    private static let story = [
        Lesson(number: 18, level: .story, title: "Layers",
               idea: "A photo is flat; layers give it depth. Put something close at the edge, the subject in the "
                   + "middle and something behind. Doorways, branches and shoulders are good foregrounds.",
               setup: CameraSetup(),
               steps: [Step("Something near, the subject, something far")],
               question: "Cover the foreground with a finger. Is something missing?",
               answer: "If not, the foreground was only in the way. If the picture falls flat, it did its job."),
        Lesson(number: 19, level: .story, title: "Wide, medium, detail",
               idea: "One photo rarely tells a story. Films and magazines use three: where we are, who is there, "
                   + "and a detail that makes it real.",
               setup: CameraSetup(),
               steps: [Step("Wide: the whole place"),
                       Step("Medium: a person or thing in it"),
                       Step("Detail: hands, a texture, a sign")],
               question: "Do the three tell a story without words?",
               answer: "If one could be left out, it repeats another. The detail is the one people forget to take."),
        Lesson(number: 20, level: .story, title: "Final project: one roll",
               idea: "Twelve photos, one film, one theme: your street, a person, the colour red, a Sunday. Decide "
                   + "the theme first. With only twelve, each one counts, as it did with real film.",
               setup: CameraSetup(lookName: "Classic Chrome"),
               steps: (0..<12).map { index in
                   Step(index == 0 ? "Choose a film and a theme, then start"
                       : index < 11 ? "Same film, same theme" : "The last one") { shot, before in
                       before.isEmpty || shot.lookName == before[0].lookName
                   }
               },
               question: "Which three would you keep, and why these?",
               answer: "Choosing is half of photography. What your three have in common is the beginning of your "
                   + "own style.")
    ]

    private static let people = [
        Lesson(number: 21, level: .people, title: "Light on a face",
               idea: "Use a window or open shade, never midday sun. Stand with your back beside the window and turn "
                   + "the person a quarter towards it: one cheek bright, the other soft, a spot of light in the eyes. "
                   + "Behind them, the light draws a rim round the hair, but the face goes dark: tap it and raise "
                   + "LIGHT. Settings: AUTO, LIGHT +0.3, Pro Neg, flash off.",
               setup: CameraSetup(bias: 0.3, lookName: "Pro Neg", flash: .off),
               steps: [Step("They face the window, you stand beside it"),
                       Step("Turn them a quarter: light from the side"),
                       Step("Window behind them: tap the face, LIGHT to +1") { shot, _ in shot.bias >= 0.6 }],
               question: "Which face has shape and still kind skin?",
               answer: "Usually the quarter turn. Straight on is safe but flat; from behind is pretty, but needs "
                   + "the extra light or the face turns grey."),
        Lesson(number: 22, level: .people, title: "Choose your angle",
               idea: "Where you hold the phone changes the person. A little above the eyes: bigger eyes, slimmer "
                   + "chin, kind to faces and selfies. At eye level: honest and natural, right for children and "
                   + "pets, so bend down. From the waist, looking up: tall and strong, but it shows the chin. "
                   + "Stay two steps away, or the nose grows. Settings: AUTO, Pro Neg.",
               setup: CameraSetup(lookName: "Pro Neg"),
               steps: [Step("At their eye level, two steps away"),
                       Step("A little above their eyes, looking down slightly"),
                       Step("From waist height, looking up, whole body")],
               question: "Which angle looks most like them?",
               answer: "For a face, eye level or just above. Keep the low angle for whole bodies, and keep the "
                   + "phone upright or buildings and legs will lean."),
        Lesson(number: 23, level: .people, title: "Where to put them",
               idea: "Turn Grid on. In the middle: calm and formal. On a side line: livelier, with space on the "
                   + "side they look or walk towards. Eyes on the upper line. With a view behind, keep them near "
                   + "you, not far away and tiny. Never cut at knees, ankles or neck. Settings: AUTO, Warm 400, Grid.",
               setup: CameraSetup(lookName: "Warm 400", showsGrid: true),
               steps: [Step("Person in the middle, eyes on the upper line"),
                       Step("On a side line, looking into the space, phone level") { shot, _ in
                           abs(shot.tilt ?? 90) <= 2
                       },
                       Step("Near you in a corner, the view filling the rest")],
               question: "In which one do you see both the person and the place?",
               answer: "The last two. A person near the camera on one side leaves the view room, and both are clear."),
        Lesson(number: 24, level: .people, title: "Scenery: horizon and depth",
               idea: "Decide what the picture is about. A great sky: horizon on the lower line. Interesting ground "
                   + "or water: on the upper line. Add something near in a bottom corner for depth. Go early or late, "
                   + "with the sun to one side. Settings: AUTO, LIGHT -0.3, Vivid 100F, Grid, level line lit.",
               setup: CameraSetup(bias: -0.3, lookName: "Vivid 100F", showsGrid: true),
               steps: [Step("Sky: horizon on the lower line, level lit") { shot, _ in abs(shot.tilt ?? 90) <= 1.5 },
                       Step("Ground: horizon on the upper line, level lit") { shot, _ in abs(shot.tilt ?? 90) <= 1.5 },
                       Step("Add something near in a bottom corner")],
               question: "Which of the three would you hang on a wall?",
               answer: "Often the one with something near: the eye has a way in. The horizon on a line, not in the "
                   + "middle, says what matters.")
    ]

    private static func isNewFilm(_ shot: Shot, _ before: [Shot]) -> Bool {
        return !before.contains { $0.lookName == shot.lookName }
    }
}
