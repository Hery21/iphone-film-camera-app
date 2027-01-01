# Device checklist

Walk through this on the iPhone 5s (iOS 12.5.8). ✓ = seen working on the phone. ☐ = built, not yet seen.
Add a line in the same commit as the feature it covers.

## Install
- ☐ `./deploy.sh` installs the app and it opens.
- ☐ iOS asks for the camera once, and for Photos at the first photo. Nothing crashes on "Don't Allow".

## Camera
- ☐ The preview is upright, not stretched, and moves smoothly with Original.
- ☐ A photo appears in Photos within a few seconds, and in the thumbnail.
- ☐ Photos taken in portrait, both landscapes, and with rotation lock on are all upright.
- ☐ FLIP: the front preview is mirrored like a mirror; the photo is not. FLASH is greyed out.
- ☐ Tap: the square appears where you tapped, and focus and brightness follow that spot (try all four corners, both
  cameras, and 1:1).
- ☐ Drag up and down changes the brightness. Hold locks (AE/AF LOCK) and a tap unlocks.
- ☐ Pinch zooms up to 5x, and the photo is zoomed too.
- ☐ FLASH off, auto and on. Timer (under ☰) 3 and 10 seconds; the shutter cancels a countdown.
- ☐ 4:3, 1:1 and 16:9: the photo contains exactly what the preview showed. The grid lies on the picture.
- ☐ With GRID on, the level's line stays on the horizon however you hold the phone, and turns orange when straight.
- ☐ Both volume buttons take a photo, no volume display appears, music keeps playing and stays at its volume.

## Film looks
- ☐ Each look: the photo matches the preview. Grain, dust and halation may be missing in the preview if the phone is
  too slow for them; note whether that happens and how smooth it is.
- ☐ Holding a frame of the strip adds and removes its ★.
- ☐ The date stamp shows today's date, upright, in portrait and landscape photos.
- ☐ Look, strength, flash, timer, shape and grid are remembered after closing the app.

## Camera
- ☐ Nothing is cut off or overlapping, on the 7 Plus and on the 5s.
- ☐ Flip (red button) and flash (top right) work; the flash glows when on.
- ☐ The cartridge's arrows step through the films. A tap opens the drawer; previews appear one by one.
- ☐ The strength slider under the drawer works. Holding a cartridge adds and removes its ★.
- ☐ After a shot nothing covers the viewfinder. The thumbnail opens the photo, shown without a paper border.
- ☐ AUTO, S, ISO, M are easy to hit. ☰ moves them to the top, shows values and ruler below the picture, and Timer,
  Shape and Grid beside the shutter. The picture keeps its size and the shutter stays free.
- ☐ AUTO makes shutter, ISO, LIGHT, WHITE and FOCUS automatic and lets a held focus go.
- ☐ The picture follows the ruler without stutter in S, ISO and M. (Below 1/30 it gets fewer frames: each takes that long.)
- ☐ Tapping SHUTTER, ISO, WHITE or FOCUS changes nothing; the ruler starts at what the camera uses. In AUTO, moving
  SHUTTER switches to S and ISO to ISO; the other one as well makes it M.
- ☐ The viewfinder is fluent on the 5s. The device's log (`idevicesyslog`, "Preview") says frames per second, time for
  each, and detail: 0 all, 1 fewer pixels, 2 without grain, dust and glow.
- ☐ ☰, "Full view": the picture fills the screen (16:9) under see-through controls that are still easy to read, in
  bright and dark scenes. "Camera view" goes back. The choice is remembered.

## Learn
- ☐ Each lesson and guide page shows its own example; the ✗ and ✓ steps stay long enough to read.
- ☐ Guide is grouped People, Selfies, Scenery, Everything else. "Set up camera" on a selfie page flips to the front,
  and on any other page back.
- ☐ LEARN opens the manual; it is readable on the small screen and scrolls smoothly.
- ☐ "Try it" sets the camera and shows the task at the foot of the picture. Do lessons 1, 4, 6 and 8 once.
- ☐ The animated examples run smoothly; dragging across one shows each step, and up and down still scrolls the page.
- ☐ A photo that does not do the task says "Not yet"; one that does goes on. Are the checks fair, or too strict?
- ☐ After the last photo the photos appear side by side with the question. "Show the answer" works.
- ☐ A half-done lesson and the ticks are still there after closing the app. END stops a lesson.
- ☐ Field guide: "Set up camera" sets dial, value, brightness and film. Try the values in real places and correct them.
- ☐ Lesson 10: what is the lowest ISO the 5s shows? The first step needs 80 or less.

## Review
- ☐ Swipe between photos, choose another look, SAVE COPY: a second photo appears in Photos.
- ☐ DELETE removes the original from the app, not from Photos.

## Robustness
- ☐ 20 photos in quick succession: no crash, all saved.
- ☐ A phone call, the lock button, the home button, and opening Apple's camera in between: the preview comes back.
- ☐ Ten minutes of use: does the phone get hot, does the preview slow down?
