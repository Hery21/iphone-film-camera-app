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
- ☐ FLASH off, auto and on. Timer (under Adjust) 3 and 10 seconds; the shutter cancels a countdown.
- ☐ 4:3, 1:1 and 16:9: the photo contains exactly what the preview showed. The grid lies on the picture.
- ☐ With GRID on, the level's line stays on the horizon however you hold the phone, and turns orange when straight.
- ☐ Both volume buttons take a photo, no volume display appears, music keeps playing and stays at its volume.

## Film looks
- ☐ Each look: the photo matches the preview. Grain, dust and halation may be missing in the preview if the phone is
  too slow for them; note whether that happens and how smooth it is.
- ☐ Holding a frame of the strip adds and removes its ★.
- ☐ The date stamp shows today's date, upright, in portrait and landscape photos.
- ☐ Look, strength, flash, timer, shape and grid are remembered after closing the app.

## Screen
- ☐ Nothing is cut off or overlapping, on the 7 Plus and on the 5s.
- ☐ The picture has the shape chosen (4:3, 1:1, 16:9), and the photo matches it.
- ☐ Each frame of the film strip shows the scene in its look; they update after a photo. Scrolling is smooth.
- ☐ Tapping the film's name shows the strength slider.
- ☐ Adjust replaces the strip with mode, values and ruler; the shutter stays free. Done closes it.
- ☐ Flip, Timer, shape and Grid appear over the print while Adjust is open.
- ☐ AUTO, S, ISO, M are easy to hit; dragging the ruler changes the chosen value; Auto beside it undoes that.

## Learn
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
