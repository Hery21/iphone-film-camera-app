# Learn: a photography course inside FilmCam

Status: built. Not yet seen on the phone. The texts and checks are in `Lessons.swift` and `Situation.swift`; where this
plan and the code differ, the code is right.

**Idea:** learn by taking photos, not by reading. Each lesson is one short idea, one task on the camera, and a check. A
field guide answers "I'm at a concert, what do I set?" and sets the camera with one tap.

## What the iPhone 5s can teach

| Topic | Practice in the app | Limits |
|---|---|---|
| Shutter, ISO, brightness, white balance, focus, composition, light, film | Yes | Shutter from 1/3 s |
| Aperture | Theory only | Fixed at f/2.2; depth of field is shown by moving closer |
| Focal length | Partly | One lens; pinch zoom only crops. Practice "zoom with your feet" |
| Long exposure | Partly | 1/3 s at most, needs support and dim light |

## Curriculum

One lesson takes about 5 minutes. "Check" is what the app can verify itself from the camera settings of the photos; the
rest the learner judges by comparing the photos.

### Level 1: See (AUTO)

| # | Lesson | Task | Check |
|---|---|---|---|
| 1 | Hold still, fill the frame | One subject three times, a step closer each time | 3 photos |
| 2 | Focus is a choice | Same scene, focus on something near, then far | 2 photos, tapped at different places |
| 3 | Thirds and a straight horizon | GRID on; subject on a line, horizon level | Grid on, level within 1 degree |
| 4 | Brighter or darker than AUTO | Same photo at -1, 0 and +1 | 3 photos, 3 brightness values |
| 5 | Where the light comes from | One face or object: light in front, beside, behind | 3 photos |

### Level 2: Time (dial on S)

| # | Lesson | Task | Check |
|---|---|---|---|
| 6 | Freeze | Something moving at 1/500 or faster | Shutter 1/500 or faster |
| 7 | Blur | The same movement at 1/15 | Shutter 1/20 or slower |
| 8 | Your own shake | Find the slowest shutter you can hold sharp | 1/60, 1/30, 1/15 and 1/8 taken |
| 9 | Panning | Follow a bike or car at 1/30 | Shutter 1/40 to 1/20 |

### Level 3: Sensitivity and exposure (ISO and M)

| # | Lesson | Task | Check |
|---|---|---|---|
| 10 | What ISO costs | The same dim scene at the lowest and at a high ISO | 2 photos, ISO at least 3 stops apart |
| 11 | The exposure triangle | M: two photos equally bright with different settings | Same exposure within 1/3 stop, shutter at least 2 stops apart |
| 12 | Reading the meter | M: bring the pointer to 0, then to -1 on purpose | Meter at 0 and at -1 |
| 13 | When the meter is wrong | Something white and something black, corrected | Brightness above 0 and below 0 |

### Level 4: Colour and mood

| # | Lesson | Task | Check |
|---|---|---|---|
| 14 | White balance | One scene at 3000 K, 5500 K and 8000 K | 3 values |
| 15 | Choosing a film | One scene with three films | 3 different films |
| 16 | Black and white | Mono 400: look for shape and contrast, not colour | Mono 400 used |
| 17 | Golden and blue hour | The same place before and after sunset | 2 photos at least 20 minutes apart |

### Level 5: Tell a story

| # | Lesson | Task | Check |
|---|---|---|---|
| 18 | Layers | Something in front, in the middle and behind | 1 photo |
| 19 | Wide, medium, detail | One place in three distances | 3 photos |
| 20 | Final project: one roll | 12 photos, one film, one theme; pick the best 3 | 12 photos with one film |

## Field guide

Starting points, to adjust by eye. "Set up camera" applies dial, value, brightness and film.

| Situation | Dial | Set | Film | Remember |
|---|---|---|---|---|
| Portrait outside | AUTO | 0 to +0.5 | Pro Neg | Shade is kinder than sun; tap the nearer eye |
| Children, pets, sport | S | 1/500 | Gold 200 | Go outside or to a window: fast needs light |
| Landscape | AUTO | -0.3 | Vivid 100F | Something in front gives depth; level the horizon |
| Sunset | AUTO | -0.7 to -1, WB 5500 | Nostalgic Neg | AUTO would brighten it and take the orange away |
| Silhouette | AUTO | -2 | Classic Neg | Subject before a bright sky, clear outline |
| Face against the light | AUTO | +1 | Pro Neg | Tap the face; the sky may turn white |
| Snow, beach | AUTO | +0.7 to +1 | Classic Chrome | The meter makes white grey |
| Street by day | S | 1/250 | Classic Chrome or Mono 400 | Find the light first, then wait for people |
| Street at night | S | 1/30 | Cine 500T | Lean on a wall; stand near lit windows |
| Concert | S | 1/125, -0.7 | Cine 500T | Tap the lit face; no flash |
| Food | AUTO | +0.3, WB until white is white | Gold 200 | Beside a window, lamps off |
| Flowing water, light trails | S | 1/3, timer 3 s | Green 200 | Dusk and a firm support; by day it is too bright |
| Party | AUTO | Flash on | Disposable 98 | One to two metres away |
| Buildings, documents | AUTO | Grid on | Original | Hold the phone parallel to the subject |

## In the app

- A seventh key, **LEARN**, opens a screen with three parts: Lessons (five levels, ticks), Guide
  (situations) and Effects (what each control and film effect does), all with animated examples.
- A lesson has: one paragraph, one drawing, "Try it". That returns to the camera, set up for the task, with the task in
  one line over the picture and a count such as 1/3.
- After the last photo: the photos side by side, one question to look at ("Which one shows the movement?"), the answer.
- Nothing is locked: any lesson can be opened at any time.
- Offline, no account, no points.

## Steps

Each step is usable by itself. Test-first; lessons, checks and situations are plain data and logic in `FilmCamCore`.

- [x] **L1 Field guide:** the situations, "Set up camera", the LEARN key. Smallest useful part.
- [x] **L2 Lessons:** texts of level 1 and 2, task line over the picture, ticks remembered.
- [x] **L3 Checks:** keep shutter, ISO, brightness, white balance and tap position with each photo; verify tasks.
- [x] **L4 Compare:** photos of a lesson side by side.
- [x] **L5 Levels 3 to 5** and the animated examples.

Not planned: automatic scoring of composition or beauty. The app would often be wrong about it.

## To check on the phone first

- That S, ISO and M work on the real camera: levels 2 and 3 depend on it.
- The slowest shutter that is still sharp, and how noisy high ISO is: lessons 8 and 10, and the values in the field guide.

## Decisions

| Question | Suggestion |
|---|---|
| Language | English, like the app |
| First step | L1, because it helps from the first day |
| Where | A LEARN key on the camera |
