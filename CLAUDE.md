# FilmCam

A film camera app for the user's own **iPhone 5s** (A7, 1 GB RAM, iOS 12.5.8) and **iPhone 7 Plus**. Swift 5, UIKit, AVFoundation, Core
Image. No store, no dependencies.

## Start here

1. This file: rules and commands.
2. [docs/PLAN.md](docs/PLAN.md): phases. Its checkboxes are the record of progress.
3. [docs/TSD.md](docs/TSD.md): how it works. [docs/device-checklist.md](docs/device-checklist.md): what was seen
   working on the phone.

## Commands

- `swift test --package-path Packages/FilmCamCore`: tests of the logic, on Linux too. Run before every commit.
- `THEOS=~/theos-swift ./build-ipa.sh`: builds `build/FilmCam.ipa` on Linux and checks it can start on iOS 12.
  `tools/install-theos.sh` installs that Theos.
- `node art/render.js`: draws the camera's parts (`art/camera.html`) and the app icon (`art/icon.html`) into `Resources`.
- `python3 art/demos.py [name ...]`: renders the animated examples of the manual (needs numpy, scipy, Pillow).
  Those that go step by step, a mistake and then its remedy, are drawn in `art/scenes.py`.
- `git push`: the `ipa` workflow builds the same on Linux. `mac-tests` tests the film looks and has
  `look-samples` to look at; Mac runners can take long to start. Its UI tests in the simulator run only when started
  by hand: screens are checked on the phone.
- `./deploy.sh`: signs the newest build with xtool and installs it on the USB-connected 5s, which is not jailbroken.

## Rules

- **Test first:** failing test, least code that passes, refactor, commit. A bug fix starts with a test that reproduces it.
- **Where code goes:** decisions in `FilmCamCore` (Foundation only, tested on Linux), rendering in `FilmCamFilters`
  (Core Image, tested on macOS), and a thin app that is checked on the phone.
- **Ponytail:** the least code that fully works. Platform features first, no dependencies, nothing speculative.
- **iOS 12:** no SwiftUI, scenes, SF Symbols or async/await. Newer API only behind `#available`.
- **Commits:** small, one behaviour each, `feat:`, `fix:`, `refactor:`, `test:` or `docs:`.
- **Be exact about proof:** say "built and tested" or "seen working on the phone", never one for the other.
- **This repository is public:** no device IDs, Apple IDs, logs or personal photos.
