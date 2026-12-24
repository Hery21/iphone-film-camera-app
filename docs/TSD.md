# FilmCam: Technical Specification Document (TSD)

Status: draft v0.1. Nothing in `FilmCam/` has been compiled yet. See section 12.

## 1. Overview

FilmCam is a native iOS camera app written in Swift 5 with UIKit. It gives manual control over exposure and focus and applies retro film looks. One binary supports iOS 12.0 and later, so it runs on an iPhone 5s (iOS 12.5.8) and an iPhone 13 Pro Max.

## 2. Constraints

| Constraint | Consequence |
|---|---|
| iPhone 5s max OS is iOS 12.5.8 | Deployment target 12.0; no SwiftUI (needs iOS 13), no scenes, no `UIWindowScene` |
| Developing on Windows/Ubuntu | AVFoundation, UIKit, Core Image cannot compile there; isolate portable logic in a SwiftPM package |
| 5s has an A7 chip and 1 GB RAM | Small preview buffers, cheap filters, no heavy per-frame allocation |
| Apple does not expose Night mode / Deep Fusion / Smart HDR to apps | Low light needs our own multi-frame merge (Phase 6) |

## 3. Architecture

```
┌─────────────────────────── FilmCam (iOS app target) ───────────────────────────┐
│ UI (UIKit)                                                                      │
│   CameraViewController ── owns ── CameraService, FilmProcessor, PhotoSaver      │
│                                                                                 │
│ Camera (AVFoundation)        Filters (Core Image)         Persistence           │
│   CameraService                FilmProcessor                PhotoSaver (Photos) │
│   DeviceCapabilities           LUTLoader                                        │
└──────────────────────────────────────┬──────────────────────────────────────────┘
                                       │ depends on
┌──────────────────────────────────────▼──────────────────────────────────────────┐
│ FilmCamCore (Swift package, Foundation only, testable on Windows/Linux/macOS)    │
│   ExposureMath · CubeLUTParser · FilmLookParams (presets)                        │
└──────────────────────────────────────────────────────────────────────────────────┘
```

Rules:
- `FilmCamCore` imports Foundation only. No UIKit, AVFoundation, CoreImage or CoreMedia.
- Hardware access lives only in `Camera/`. UI never touches `AVCaptureDevice` directly.
- Anything newer than iOS 12 is guarded with `#available` and surfaced through `DeviceCapabilities`.

## 4. Modules

### 4.1 FilmCamCore

| File | Responsibility |
|---|---|
| `ExposureMath.swift` | Slider (0...1) ↔ shutter seconds and ISO on a log scale; clamping; shutter label ("1/250", "2.0s") |
| `CubeLUTParser.swift` | Parse Adobe/Resolve `.cube` 3D LUT text into float RGBA data. Rejects 1D LUTs and bad counts. |
| `FilmLookParams.swift` | Codable look description and built-in presets |

### 4.2 Camera

| File | Responsibility |
|---|---|
| `CameraService.swift` | Owns `AVCaptureSession`, input, `AVCapturePhotoOutput`. Serial `sessionQueue`. Manual exposure, focus, white balance. Photo capture. |
| `DeviceCapabilities.swift` | Snapshot of what the active device supports: ISO and shutter ranges, manual focus, max WB gain, available lenses |
| `PhotoSaver.swift` | Authorization and saving JPEG data to the photo library |

### 4.3 Filters

| File | Responsibility |
|---|---|
| `FilmProcessor.swift` | Applies a `FilmLookParams` to a `CIImage`, and JPEG data → JPEG data |
| `LUTLoader.swift` | Loads `.cube` from the bundle, caches, returns a configured `CIColorCube` |

### 4.4 UI

| File | Responsibility |
|---|---|
| `CameraViewController.swift` | Preview layer, shutter button, mode selector (Auto / Shutter / ISO / Focus / WB), slider, look picker |
| `AppDelegate.swift` | Creates the window and root controller (no storyboard, no scenes) |

## 5. Capture pipeline

### 5.1 Stage 1 (M1): preview layer + post-capture look
```
AVCaptureDevice → AVCaptureSession → AVCaptureVideoPreviewLayer (unfiltered preview)
                                   → AVCapturePhotoOutput (JPEG)
                                          ↓ Data
                                   FilmProcessor.processJPEG(look)
                                          ↓ Data
                                   PhotoSaver → Photos
```
Chosen for simplicity and the best preview frame rate on the A7.

### 5.2 Stage 2 (M2 live preview, required for v1): video data output + Core Image/Metal
```
AVCaptureVideoDataOutput (BGRA, ~720p on 5s)
   → CVPixelBuffer → CIImage → FilmProcessor.apply → CIContext(MTLDevice) → MTKView
```
Aids (histogram, peaking, zebras) read the same buffer. Buffers are throttled: aids may run at lower rate than the preview.

## 6. Manual controls

| Control | API | Notes |
|---|---|---|
| Shutter + ISO | `setExposureModeCustom(duration:iso:completionHandler:)` | Clamp to `activeFormat.minExposureDuration...max` and `minISO...maxISO` |
| Exposure compensation (auto mode) | `setExposureTargetBias(_:)` | |
| Focus | `setFocusModeLocked(lensPosition:)` | Only if `isLockingFocusWithCustomLensPositionSupported` |
| White balance | `deviceWhiteBalanceGains(for: temperature/tint)` then `setWhiteBalanceModeLocked(with:)` | Each gain clamped to `1...maxWhiteBalanceGain` |
| Back to auto | `exposureMode = .continuousAutoExposure`, etc. | Check `isExposureModeSupported` first |

All device changes happen inside `lockForConfiguration()` on `sessionQueue`.

Slider mapping uses a log scale for shutter and ISO because their useful range spans several stops.

## 7. Device capability matrix

| Feature | API | Min iOS | 5s | 13 PM |
|---|---|---|---|---|
| Manual exposure/focus/WB | AVCaptureDevice | 8 | yes | yes |
| `AVCapturePhotoOutput` | | 10 | yes | yes |
| `AVCapturePhoto`, `fileDataRepresentation` | | 11 | yes | yes |
| RAW (Bayer DNG) | `availableRawPhotoPixelFormatTypes` | 10 | no (empty) | yes |
| HEIC | `AVVideoCodecType.hevc` | 11 | no (A7 lacks HEVC encode) | yes |
| ProRAW | `isAppleProRAWSupported` | 14.3 | no | yes |
| Ultra-wide / telephoto | `DiscoverySession` | 13 (ultra-wide) | no | yes |
| ProRes video | | 15.1 | no | yes |

Detection is by querying the live device and output, never by device model name.

## 8. Film look model

`FilmLookParams` (Codable):

| Field | Range | Effect |
|---|---|---|
| `contrast` | 0.5...1.5 | `CIColorControls` |
| `saturation` | 0...2 | `CIColorControls` |
| `fade` | 0...1 | Lifts black point (`CIColorMatrix` bias) |
| `warmth` | -1...1 | Red/blue channel gain |
| `grain` | 0...1 | `CIRandomGenerator` → mono → soft-light composite |
| `vignette` | 0...1 | `CIVignette` |
| `lutName` | optional | `.cube` file in `Resources/LUTs`, via `CIColorCube` |
| `dateStamp` | bool | Orange timestamp bottom-right |

Order of operations: orientation → color controls → warmth → fade → LUT → vignette → grain → date stamp.

LUT format: `.cube`, `LUT_3D_SIZE` N, N³ lines of `r g b` floats in 0...1, red index varying fastest (matches `CIColorCube`).

## 9. Concurrency and performance

- `sessionQueue` (serial): all `AVCaptureSession` / device configuration.
- Processing queue (utility QoS): `FilmProcessor` work. UI updates on main.
- One shared `CIContext`; never create per frame.
- 5s budget: preview 720p, aids at ≤15 fps, no allocations in the frame callback, drop frames when busy (`alwaysDiscardsLateVideoFrames = true`).
- Handle `AVCaptureSession` runtime errors and interruptions (phone call, backgrounding).

## 10. Permissions and privacy

| Key | Why |
|---|---|
| `NSCameraUsageDescription` | Live preview and capture |
| `NSPhotoLibraryAddUsageDescription` | Save photos (add-only access) |

No network access, analytics or accounts. Photos never leave the device. Location EXIF is not written.

## 11. Build, test, deploy

| Task | How | Where |
|---|---|---|
| Unit tests for core logic | `swift test --package-path Packages/FilmCamCore` | Windows, Linux, macOS, CI |
| Generate Xcode project | `xcodegen generate` from `project.yml` | macOS (CI or local) |
| Build unsigned `.ipa` | GitHub Actions workflow `.github/workflows/build.yml` | macOS runner |
| Install on iPhone | Sideloadly / AltStore with a free Apple ID (7-day expiry) | Windows |
| Debug, profile, simulate | Xcode | Mac, when available |

`.xcodeproj` is generated and git-ignored. `project.yml` is the source of truth.

## 12. Known gaps and unverified assumptions

- **Nothing in `FilmCam/` has been compiled.** It was written without a Swift or Xcode toolchain. Expect small compile errors on the first CI run.
- Whether current Sideloadly/AltStore can install on iOS 12.5.8 is unverified. Test in Phase 0.
- The minimum iOS deployment target of the newest Xcode on GitHub's macOS runners should be checked; if iOS 12 is rejected, pin an older Xcode in the workflow.
- Free-ID sideloading cannot attach a debugger; use on-screen logs or `os_log` until a Mac is available.
- CI builds only prove it compiles, not that the camera behaves correctly.
- Layout on a 4-inch screen (5s) and a 6.7-inch screen (13 PM) needs manual checking.

## 13. Test plan

| Level | What | Tool |
|---|---|---|
| Unit | Exposure mapping, label formatting, LUT parsing, preset sanity | XCTest in `FilmCamCore` |
| Build | Project generates and compiles for device | CI |
| Manual (device) | Permission flow, preview, each manual control, save to Photos, each look, rotation lock, backgrounding | 5s and 13 PM |
| Performance | Frame rate and memory with aids and filters on | Instruments (needs Mac) |
