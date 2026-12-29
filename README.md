# FilmCam

Manual-control camera with retro film looks for iPhone. Made for the **iPhone 5s (iOS 12.5.8)**; newer iPhones should work too.

Swift 5, UIKit, AVFoundation, Core Image. Deployment target iOS 12.2.

## Docs
- [docs/PLAN.md](docs/PLAN.md): goals, phases, risks, what you need
- [docs/TSD.md](docs/TSD.md): technical specification
- [docs/install.md](docs/install.md): build and install from Linux

- [docs/device-checklist.md](docs/device-checklist.md): what to try on the phone

<img src="Resources/body@2x.png" width="240" alt="The camera body">

## What it does
- Live film looks with a strength slider: grain, halation, light leaks, dust, date stamp
- Tap to focus, drag for brightness, hold to lock, pinch to zoom, flash, timer, grid, 4:3 / 1:1 / 16:9, volume buttons
- Looks and works like a camera: mode switch, value ruler, status display, 35mm film cartridges
- Shutter, ISO, focus and white balance, each manual or automatic; grid with a level
- A photography course of 20 lessons with tasks on the camera, and a field guide that sets it up for 14 situations
- Animated examples of what every control and film effect does
- Keeps the originals, so a photo can be developed again with another look

**Status:** v1 is built and tested in CI. **It has not been run on a phone yet.**

## Install

```bash
./deploy.sh
```

## Test

```bash
swift test --package-path Packages/FilmCamCore
```

## Credits

Photos in the animated examples: see [art/photos/CREDITS.md](art/photos/CREDITS.md).
