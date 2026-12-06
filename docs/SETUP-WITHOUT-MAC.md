# Developing and Testing Without a Mac

Goal: write Swift on Windows/Ubuntu, build in the cloud, install on your iPhones.

> Unverified: parts of this flow (especially installing on iOS 12.5.8) have not been tested. Phase 0 exists to find out.

## 1. One-time setup

1. **Editor:** VS Code with the Swift extension (optional; any editor works).
2. **Swift toolchain (optional but useful):** install Swift for Windows or Linux from swift.org so you can run the core tests locally.
   ```powershell
   swift test --package-path Packages/FilmCamCore
   ```
3. **Git and a GitHub account.** Create an empty repository.
4. **Apple ID:** a free one is enough for installing on your own phones.
5. **Sideloading tool on Windows:** Sideloadly or AltStore. Check that it lists support for iOS 12.5.x.

## 2. Build in the cloud

```powershell
git init
git add .
git commit -m "Initial FilmCam scaffold"
git remote add origin <your repo URL>
git push -u origin main
```

The workflow in `.github/workflows/build.yml`:
1. Runs the `FilmCamCore` tests.
2. Generates the Xcode project with XcodeGen.
3. Builds for device without code signing.
4. Uploads `FilmCam-unsigned.ipa` as an artifact.

Download the artifact from the Actions tab on GitHub.

## 3. Install on the iPhone

1. Connect the iPhone by USB and trust the computer.
2. Open Sideloadly, drag in `FilmCam-unsigned.ipa`, enter your Apple ID, click Start.
3. On the phone: Settings → General → Profiles / Device Management → trust your Apple ID.
4. Free-ID installs expire after **7 days**. Reinstall to refresh.

## 4. Limits of this setup

- No debugger, no Instruments, no simulator.
- Each test cycle is minutes, not seconds. Batch changes.
- Add on-screen debug labels while developing (e.g., the active ISO/shutter range).
- If CI fails, read the log from the Actions tab and fix compile errors first.

## 5. When a Mac arrives

1. Install Xcode (a version that can still target iOS 12.0 and deploy to your 5s).
2. `brew install xcodegen`, then `xcodegen generate`, then open `FilmCam.xcodeproj`.
3. Plug in each iPhone and run directly. Use Instruments for performance on the 5s.
