# Building and installing without a Mac

The same route as the user's other iOS projects (reader-ipad3, yt-old-idevice): a Linux PC and a USB cable. The one
difference is that Swift for iOS needs Xcode, so GitHub Actions builds the app instead of Theos.

## Once

1. `libimobiledevice` tools (`idevice_id`, `ideviceinfo`), and `ideviceinstaller` for a jailbroken phone.
2. [xtool](https://github.com/xtool-org/xtool), logged in with an Apple ID. A free one is enough.
3. GitHub's `gh`, logged in.

## Every time

1. Push. The `build` workflow tests and builds `FilmCam-ipa`.
2. Connect the 5s over USB, unlock it, tap Trust.
3. Install the newest successful build of the current branch:

```bash
./deploy.sh
```

4. The first time, on the phone: Settings > General > Device Management > trust the Apple ID.

A free Apple ID's signature lasts **7 days**; run `./deploy.sh` again after that. Settings and originals should stay (not tried yet).

If the 5s is jailbroken with AppSync Unified, no Apple ID is needed and nothing expires:

```bash
./deploy.sh --jailbroken
```

> Not tried yet: xtool on iOS 12.5.8. On the iPad 3 (32-bit, iOS 9) it failed; on a 64-bit iPhone it is the route
> reader-ipad3 uses. On Windows, Sideloadly can install the same `FilmCam.ipa`.

## When it goes wrong

- The app's log: `idevicesyslog -m FilmCam`. Crash reports: `idevicecrashreport -e -k <dir>`, outside this repository.
