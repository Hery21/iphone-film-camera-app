# FilmCam: Project Plan

Working name: **FilmCam** (rename freely; see `project.yml`).
A film camera app for iPhone, with manual controls one tap away.

## 1. Goals

1. Film first: retro looks (grain, fade, vignette, halation, light leaks, LUTs, date stamp, frames), visible live in the viewfinder.
2. The everyday basics people expect from any camera app: tap to focus, flash, zoom, timer, photo review.
3. Manual shutter, ISO, focus and white balance on the mode dial.
4. All of this on **iPhone 5s (iOS 12.5.8)** and **iPhone 13 Pro Max** from one codebase. Features turn on or off by detecting the device at runtime.
5. Developable from **Windows/Ubuntu** until a Mac is available.

Non-goals (for now): App Store release, social features, cloud sync, Android.

Not possible: a real aperture control. Both target phones have fixed-aperture lenses. Simulated background blur from depth data could work on the 13 Pro Max but not on the 5s; it is not planned for v1.

## 2. Target devices

| | iPhone 5s | iPhone 13 Pro Max |
|---|---|---|
| OS | iOS 12.5.8 (max) | current iOS |
| Chip | A7 | A15 |
| Rear cameras | 1 (8MP) | 3 (0.5x, 1x, 3x) |
| RAW | no | ProRAW (iOS 14.3+) |
| Formats | JPEG | JPEG, HEIC, ProRAW |
| Video | up to 1080p60 | 4K, ProRes (iOS 15.1+) |

Deployment target: **iOS 12.2**. Everything newer sits behind `#available` checks.

## 3. Scope by phase

Checkboxes are the working to-do list. "Mac?" says whether a step can only be verified on a real device.

### Phase 0: Foundation (Windows-friendly)
- [x] Repo layout, plan, TSD (this folder)
- [x] `FilmCamCore` Swift package: pure logic, testable without Apple frameworks
- [x] XcodeGen spec + GitHub Actions workflow
- [x] Push to GitHub and get the first CI build green
- [ ] Install a build on the 5s (see `install.md`). Mac?: yes, device test

**v1 is Phases 0 to 3.** A tick means built and tested as far as CI can. What was seen working on the phone is recorded
in [device-checklist.md](device-checklist.md).

### Phase 1: Everyday camera (M1)
- [x] Live preview, shutter button, save JPEG to Photos
- [x] Camera and photo-library permission flow
- [x] Front/back switch
- [x] Tap to focus and expose, with drag to adjust brightness; long-press to lock
- [x] Flash off/auto/on (hidden where the camera has none)
- [x] Pinch to zoom
- [x] Self-timer (3 s / 10 s)
- [x] Grid overlay
- [x] Aspect ratios: 4:3, 1:1, 16:9
- [x] Last-photo thumbnail and simple review
- [x] Volume button as shutter, haptic and visual capture feedback
- Done when: a photo taken in the app appears in Photos on both phones, and each control above works on both (where the hardware supports it).

### Phase 2: Film looks (M2)
- [x] `FilmLookParams` presets applied to saved photos
- [x] Grain, fade, vignette, warmth, date stamp
- [x] Live filtered preview (video data output + Metal), reduced resolution on the 5s
- [x] Look picker with favorites
- [x] 17 looks (to be polished on real photos)
- [x] Look strength slider
- [x] Halation (red glow around highlights), light leaks, dust
- [ ] Bundled `.cube` LUTs: skipped for now. The looks are parameters; the loader is there for Phase 5
- [x] Keep the original so the look can be changed later
- Done when: saved photo matches the preview look, and the preview holds 20+ fps on the 5s.

### Phase 3: Pro mode (M3)
- [x] A camera body like a DSLR's: mode switch (AUTO, S, ISO, M), value ruler, status display, film cartridges
- [x] Shutter, ISO, focus and white balance on the ruler; full-width picture on demand
- [x] Values clamped to `activeFormat` limits per device
- [x] Automatic again per control
- [x] Shutter priority and ISO priority: set one, the app adjusts the other
- Done when: shutter and ISO visibly change the preview on both phones, and in a priority mode the exposure follows changing light.

### Phase 4: Pro aids (M4)
- [x] Level, together with the grid
- [ ] Histogram (Core Image `CIAreaHistogram`)
- [ ] Focus peaking and zebras (Core Image or Metal)
- Done when: peaking and histogram run at 20+ fps on the 5s with a 720p preview.

### Phase 5: Extra modes (M5)
- [ ] Film roll mode (optional, see section 6): pick a film, shoot 24 or 36, see the photos when the roll is finished
- [ ] Frames and borders
- [ ] User-imported `.cube` LUTs
- [ ] Double exposure, burst, time-lapse
- [ ] Lens picker (13 Pro Max only)
- [ ] RAW/ProRAW, HEIC (13 Pro Max only; its cameras are 12MP)
- [ ] Video: 1080p60 on 5s; 4K and ProRes on 13 Pro Max

### Learning mode
- [x] A photography course and a field guide in the app: see [LEARN.md](LEARN.md)

### Phase 6: Quality (M6)
- [ ] Multi-frame low-light merge (own implementation; Apple's Night mode is not available to apps)
- [ ] Performance pass on the A7
- [ ] Crash and memory checks

### Phase 7: Release (optional)
- [x] Icon
- [ ] Name, privacy policy
- [ ] Apple Developer membership ($99/yr), TestFlight, App Store

## 4. What you need

| Need | For | When |
|---|---|---|
| Windows/Ubuntu PC + editor (VS Code with Swift extension) | Writing code, running `FilmCamCore` tests | Now |
| GitHub account | Free macOS CI builds | Phase 0 |
| Sideloading tool (Sideloadly or AltStore) | Installing builds on iPhone from Windows | Phase 0 |
| Apple ID (free) | Signing for your own devices; installs expire after 7 days | Phase 0 |
| Mac with Xcode | Debugger, profiling, simulator, fast iteration | When available |
| Apple Developer Program | TestFlight, App Store | Phase 7 only |

## 5. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Camera code cannot be run on Windows | Slow feedback; bugs found late | Keep logic in `FilmCamCore`; thin camera layer; CI build on every push |
| Sideloading on iOS 12.5.8 may not work with current tools | Cannot test on 5s | Verify early with an empty app (Phase 0) |
| Newer Xcode may raise the minimum iOS target | Build breaks for iOS 12 | Pin the Xcode version in CI; check Apple's current requirement |
| A7 too slow for live filters (now in v1) plus aids | Stutter | Prototype live preview on the 5s at the start of Phase 2; lower preview resolution, skip costly effects (halation, grain) in its preview, drop aids, Metal |
| No RAW, HEIC or 4K on the 5s | Feature gaps | Capability detection; hide unsupported controls |
| Free Apple ID installs expire in 7 days | Reinstall weekly | Accept for now; buy a Mac or the Developer Program later |

## 6. Open decisions

1. Final app name. Bundle ID is `io.github.hery21.filmcam`, like the user's other apps.
2. Include video in v1? Default: no, photos first.
3. Publish publicly? Default: no.
4. Film roll mode: build it, and if so should it be the default mode? Default: optional mode in Phase 5.
5. Originals: kept in the app, the newest 50 (about 150 MB). Change the limit in `Darkroom` if that is too many or too few.

Current assumptions (revisit if they change):
- Film first, manual controls second.
- The 5s stays supported. This rules out SwiftUI and limits live effects; dropping it would simplify the app considerably.
- Live filtered preview is part of v1.

## 7. Suggested order of work

1. Phase 0: CI and a "hello camera" install on the 5s. This de-risks the whole toolchain.
2. M1: a camera that is pleasant for everyday use.
3. M2: film looks with live preview, the main reason to use the app.
4. M3: Pro mode. This completes v1.
5. M4, M5, M6 as time allows.
