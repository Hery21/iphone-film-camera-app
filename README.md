# FilmCam

Manual-control camera with retro film looks for iPhone. Target devices: **iPhone 5s (iOS 12.5.8)** and **iPhone 13 Pro Max**.

Swift 5, UIKit, AVFoundation, Core Image. Deployment target iOS 12.0.

## Docs
- [docs/PLAN.md](docs/PLAN.md): goals, phases, risks, what you need
- [docs/TSD.md](docs/TSD.md): technical specification
- [docs/SETUP-WITHOUT-MAC.md](docs/SETUP-WITHOUT-MAC.md): build and install from Windows/Ubuntu

## Layout
```
filmcam-ios/
├─ project.yml                 XcodeGen spec (generates FilmCam.xcodeproj)
├─ .github/workflows/build.yml CI: tests + unsigned IPA on a macOS runner
├─ FilmCam/                    iOS app target
│  ├─ App/                     AppDelegate, LaunchScreen
│  ├─ Camera/                  CameraService, DeviceCapabilities, PhotoSaver
│  ├─ Filters/                 FilmProcessor, LUTLoader
│  ├─ UI/                      CameraViewController
│  └─ Resources/LUTs/          .cube LUT files
└─ Packages/FilmCamCore/       Pure-Swift logic + tests (runs on Windows/Linux)
```

## Status
Scaffold only. The app target compiles in CI, but **it has not been run on a phone yet**. The core package is plain Swift and can be tested locally:

```powershell
swift test --package-path Packages/FilmCamCore
```

Before building, change the bundle ID in `project.yml` (`com.example.filmcam`).
