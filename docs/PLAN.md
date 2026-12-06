# FilmCam: Project Plan

Working name: **FilmCam** (rename freely; see `project.yml`).
A manual-control camera app with retro film looks for iPhone.

## 1. Goals

1. Manual shutter, ISO, focus and white balance on **iPhone 5s (iOS 12.5.8)** and **iPhone 13 Pro Max**.
2. Live and post-capture retro film looks (grain, fade, vignette, LUTs, date stamp, frames).
3. One codebase. Features turn on or off by detecting the device at runtime.
4. Developable from **Windows/Ubuntu** until a Mac is available.

Non-goals (for now): App Store release, social features, cloud sync, Android.

## 2. Target devices

| | iPhone 5s | iPhone 13 Pro Max |
|---|---|---|
| OS | iOS 12.5.8 (max) | current iOS |
| Chip | A7 | A15 |
| Rear cameras | 1 (8MP) | 3 (0.5x, 1x, 3x) |
| RAW | no | ProRAW (iOS 14.3+) |
| Formats | JPEG | JPEG, HEIC, ProRAW |
| Video | up to 1080p60 | 4K, ProRes (iOS 15.1+) |

Deployment target: **iOS 12.0**. Everything newer sits behind `#available` checks.

## 3. Scope by phase

Checkboxes are the working to-do list. "Mac?" says whether a step can only be verified on a real device.

### Phase 0: Foundation (Windows-friendly)
- [x] Repo layout, plan, TSD (this folder)
- [x] `FilmCamCore` Swift package: pure logic, testable without Apple frameworks
- [x] XcodeGen spec + GitHub Actions workflow
- [ ] Push to GitHub and get the first CI build green
- [ ] Install an unsigned build on the 5s (see `SETUP-WITHOUT-MAC.md`). Mac?: yes, device test

### Phase 1: Basic camera (M1)
- [ ] Live preview, shutter button, save JPEG to Photos
- [ ] Camera and photo-library permission flow
- [ ] Front/back switch
- Done when: a photo taken in the app appears in Photos on both phones.

### Phase 2: Manual controls (M2)
- [ ] Shutter, ISO, focus, white balance sliders with Auto toggle
- [ ] Values clamped to `activeFormat` limits per device
- [ ] Exposure/focus lock
- Done when: shutter and ISO visibly change the preview on both phones.

### Phase 3: Pro aids (M3)
- [ ] Grid, level
- [ ] Histogram (Core Image `CIAreaHistogram`)
- [ ] Focus peaking and zebras (Core Image or Metal)
- Done when: peaking and histogram run at 20+ fps on the 5s with a 720p preview.

### Phase 4: Film looks (M4)
- [ ] `FilmLookParams` presets applied to saved photos
- [ ] `.cube` LUT import
- [ ] Grain, fade, vignette, warmth
- [ ] Date stamp and frames
- [ ] Live filtered preview (video data output, then Metal)
- Done when: saved photo matches the preview look.

### Phase 5: Extra modes (M5)
- [ ] Self-timer, burst, time-lapse, double exposure
- [ ] Lens picker (13 Pro Max only)
- [ ] RAW/ProRAW, HEIC, 48MP-class options (13 Pro Max only)
- [ ] Video: 1080p60 on 5s; 4K and ProRes on 13 Pro Max

### Phase 6: Quality (M6)
- [ ] Multi-frame low-light merge (own implementation; Apple's Night mode is not available to apps)
- [ ] Performance pass on the A7
- [ ] Crash and memory checks

### Phase 7: Release (optional)
- [ ] Icon, name, privacy policy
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
| A7 too slow for live filters plus aids | Stutter | Lower preview resolution, drop aids on old devices, Metal |
| No RAW, HEIC or 4K on the 5s | Feature gaps | Capability detection; hide unsupported controls |
| Free Apple ID installs expire in 7 days | Reinstall weekly | Accept for now; buy a Mac or the Developer Program later |

## 6. Open decisions

1. Final app name and bundle ID (placeholder: `com.example.filmcam`).
2. Live filtered preview vs preview-with-unfiltered-capture for v1. Default: apply looks after capture first, live later.
3. Include video in v1? Default: no, photos first.
4. Publish publicly? Default: no.

## 7. Suggested order of work

1. Phase 0 CI and a "hello camera" install on the 5s. This de-risks the whole toolchain.
2. M1 and M2 (a working manual camera).
3. M4 (film looks), since that is the main visual hook.
4. M3, M5, M6 as time allows.
