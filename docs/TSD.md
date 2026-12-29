# FilmCam: Technical Specification Document (TSD)

Status: v1 is built. It has not been run on a phone yet; see section 12.

## 1. Overview

FilmCam is a native iOS camera app written in Swift 5 with UIKit. It gives manual control over exposure and focus and applies retro film looks. One binary supports iOS 12.2 and later, so it runs on an iPhone 5s (iOS 12.5.8) and an iPhone 13 Pro Max.

## 2. Constraints

| Constraint | Consequence |
|---|---|
| iPhone 5s max OS is iOS 12.5.8 | Deployment target 12.2; no SwiftUI (needs iOS 13), no scenes, no `UIWindowScene` |
| Developing on Windows/Ubuntu | AVFoundation, UIKit, Core Image cannot compile there; isolate portable logic in a SwiftPM package |
| 5s has an A7 chip and 1 GB RAM | Small preview buffers, cheap filters, no heavy per-frame allocation |
| Apple does not expose Night mode / Deep Fusion / Smart HDR to apps | Low light needs our own multi-frame merge (Phase 6) |

## 3. Architecture

```
FilmCam (app)            thin: UIKit screens, AVFoundation, Photos
  UI/       CameraViewController, CameraBody (mode switch, ruler, display), PreviewView, LookPicker, ReviewViewController, LearnViewController, ManualPageViewController, DemoView, Theme
  Camera/   CameraService, DeviceCapabilities, VolumeShutter, SimulatedCamera (simulator only)
  Photos/   Darkroom
     │
FilmCamFilters           Core Image: FilmProcessor, LUTLoader. Tested on macOS.
     │
FilmCamCore              Foundation only: all decisions. Tested on Linux and macOS.
```

Rules:
- `FilmCamCore` imports Foundation only (and CoreGraphics on Apple platforms, for `CGRect`).
- `AVCaptureDevice` is used only in `Camera/`.
- Anything newer than iOS 12 is guarded with `#available`.

## 4. Modules

| Core file | Decides |
|---|---|
| `Framing` | Crops for each aspect ratio, letterboxing, tap position to sensor position |
| `ExposureMath`, `ExposureControl` | Slider scales and labels; brightness drag; shutter and ISO priority |
| `FilmLookParams`, `ColorMatrix` | The looks, their strength, and their colour work as one matrix |
| `CameraControls` | What the mode switch, the ruler and taps on the display do |
| `Lessons`, `LearnProgress`, `Situation` | The course: texts, tasks and their checks, progress; the field guide |
| `Feature` | What each control and film effect does |
| `CameraSettings` | Everything remembered between launches, favourites |
| `CaptureOrientation` | How the phone is held, from gravity |
| `PreviewBudget` | When the preview must drop costly effects |
| `OriginalsStore` | Originals with their edits, and which ones to delete |
| `CubeLUTParser`, `DateStamp` | `.cube` files; the text of the stamp |

| App file | Does |
|---|---|
| `CameraService` | Session, capture, focus, zoom and manual controls, on one serial queue |
| `Darkroom` | Keeps the original, develops it and saves to Photos, on its own serial queue |
| `VolumeShutter` | Volume buttons. iOS 12 has no API: it watches the volume and puts it back |
| `CameraBody` | The drawn camera. All positions are on the 5s's 320 x 568; other phones scale the whole body |
| `PreviewView` | `MTKView` that draws each frame with the look |

## 5. Capture pipeline

```
AVCaptureVideoDataOutput (4:2:0, preview-sized with the photo preset)
   → crop → scale to the screen → FilmProcessor.apply → MTKView
AVCapturePhotoOutput (JPEG)
   → OriginalsStore → FilmProcessor.develop (upright, crop, look, metadata) → Photos
```

- One frame is drawn at a time; frames that arrive meanwhile are skipped.
- Texture (grain, dust, glow) is sized relative to the picture, so preview and photo match.
- If frames keep taking longer than 1/20 s, the preview leaves out grain, dust and halation until the app restarts.
  Photos always get everything.

## 6. Manual controls

The artwork is drawn in `art/camera.html`; `node art/render.js` turns it into the images in `Resources`.

| Control | API | Notes |
|---|---|---|
| Shutter + ISO | `setExposureModeCustom(duration:iso:completionHandler:)` | Clamp to `activeFormat.minExposureDuration...max` and `minISO...maxISO` |
| Exposure compensation (auto mode) | `setExposureTargetBias(_:)` | |
| Focus | `setFocusModeLocked(lensPosition:)` | Only if `isLockingFocusWithCustomLensPositionSupported` |
| White balance | `deviceWhiteBalanceGains(for: temperature/tint)` then `setWhiteBalanceModeLocked(with:)` | Each gain clamped to `1...maxWhiteBalanceGain` |
| Back to auto | `exposureMode = .continuousAutoExposure`, etc. | Check `isExposureModeSupported` first |

All device changes happen inside `lockForConfiguration()` on `sessionQueue`.

With only shutter or only ISO fixed, the other follows `exposureTargetOffset` a few times per second.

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
| `contrast`, `saturation`, `fade`, `warmth`, `splitTone`, `tint`, `greenShadows` | see code | Combined into one `CIColorMatrix` |
| `halation` | 0...1 | Blurred red copy of the highlights, screened on |
| `lightLeak` | 0...1 | Orange radial gradient at one edge, screened on |
| `vignette` | 0...1 | Radial gradient, multiplied |
| `dust`, `grain` | 0...1 | Drawn specks and hairs, screened on; `CIRandomGenerator`, soft-lit |
| `lutName` | optional | `.cube` file in `Resources/LUTs` |
| `dateStamp` | bool | Orange date at the bottom right |

Order: halation → colour matrix → LUT → light leak → vignette → dust → grain → date stamp.

Core Image's working space is set to sRGB, not its linear default: contrast, fade and `.cube` files are meant for
gamma-encoded values.

## 9. Concurrency and performance

- `filmcam.session` (serial): all session and device work. `filmcam.video`: frames. `filmcam.darkroom` (serial): photos.
  Main: UI and drawing the preview.
- One `CIContext` for the preview and one for the darkroom, never one per frame.
- The session restarts by itself after interruptions; `CameraService` restarts it after a media services reset.

## 10. Permissions and privacy

| Key | Why |
|---|---|
| `NSCameraUsageDescription` | Live preview and capture |
| `NSPhotoLibraryAddUsageDescription` | Save photos (add-only access, iOS 14 and later) |
| `NSPhotoLibraryUsageDescription` | Save photos on iOS 12, which knows only full access; the app never reads the library |

No network access, analytics or accounts. Photos never leave the device. No location is written. The camera's own
metadata (exposure, time, model) is kept in the photo.

## 11. Build, test, deploy

| Task | How | Where |
|---|---|---|
| Logic tests | `swift test --package-path Packages/FilmCamCore` | Linux, CI |
| Film look tests, samples of every look | same command | macOS (CI) |
| UI tests with a stand-in camera, screenshots | scheme `FilmCam` | CI simulator |
| Build the `.ipa` | `./build-ipa.sh` (Theos) | Linux, CI |
| Sign and install | `./deploy.sh` | Linux PC with the phone on USB |

`project.yml` (XcodeGen) is only for the simulator tests.

## 12. Unverified

- **Nothing has been run on a phone.** Work through `device-checklist.md`.
- Whether xtool can install on iOS 12.5.8.
- The preview's frame rate on the A7.
- The simulator runs a much newer iOS than 12.5.8, so UI tests do not prove iOS 12 behaviour.

## 13. Test plan

| Level | What | Where |
|---|---|---|
| Unit | Everything in `FilmCamCore` | Linux, CI |
| Pixels | Each effect, metadata, orientation, crops | CI (macOS) |
| UI | Shoot, choose a look, review, save; Pro controls | CI (simulator) |
| Device | `device-checklist.md` | iPhone 5s |
