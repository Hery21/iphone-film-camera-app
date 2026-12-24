# Building and installing without a Mac

The same route as the user's other apps: Theos builds, xtool signs with a free Apple ID and installs over USB. The
iPhone 5s is not jailbroken, so `ideviceinstaller` with AppSync, as on the iPad 3, does not work for it.

## Install

On the Ubuntu PC, with `xtool` logged in (`xtool auth status`) as for Vidya and CTML, and `gh` logged in.
Connect the 5s, unlock it, tap Trust.

```bash
./deploy.sh
```

This takes the newest build from GitHub. With a file instead:

```bash
./deploy.sh FilmCam.ipa
```

The first time, on the phone: Settings > General > Device Management > trust the Apple ID.

The signature lasts **7 days**; after that the app does not open until you run `./deploy.sh` again. Settings and
originals should stay (not tried yet). A free Apple ID also allows only a few apps per phone at a time.

> Not tried yet: xtool on iOS 12. It works on the user's newer iPhone. The backup is Sideloadly on Windows.

## Build

GitHub builds the `.ipa` on every push (workflow `ipa`). To build it yourself on Linux:

```bash
THEOS=~/theos-swift tools/install-theos.sh
```

```bash
THEOS=~/theos-swift ./build-ipa.sh
```

A folder of its own, because `~/theos` has the smaller toolchain without Swift that the other apps are built with.

`build-ipa.sh` refuses an app that would not start on iOS 12: Apple has since moved AVAudioSession and Swift's
Foundation to other libraries, and the linker has to be told (see `Makefile`).

## When it goes wrong

- The app's log: `idevicesyslog -p FilmCam`. Crash reports: `idevicecrashreport -e -k <dir>`, outside this repository.
