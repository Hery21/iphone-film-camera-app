#!/usr/bin/env bash
# Builds build/FilmCam.ipa with Theos and checks that it can start on iOS 12.
set -euo pipefail
cd "$(dirname "$0")"
export THEOS="${THEOS:-$HOME/theos}"
bin=$THEOS/toolchain/linux/iphone/bin
[ -x "$bin/swiftc" ] || { echo "Theos with its Swift toolchain is missing in $THEOS: see docs/install.md" >&2; exit 1; }

make clean >/dev/null
make FINALPACKAGE=1

app=.theos/obj/FilmCam.app
file "$app/FilmCam" | grep -q arm64 || { echo "FAIL: not arm64" >&2; exit 1; }
"$bin/otool" -l "$app/FilmCam" | grep -q 'minos 12.2' || { echo "FAIL: not for iOS 12.2" >&2; exit 1; }
# Linked to where only newer iOS has a symbol (see Makefile): iOS 12 would refuse to start the app.
"$bin/nm" -m -u "$app/FilmCam" | python3 tools/moved-symbols.py check "$THEOS/sdks/iPhoneOS16.5.sdk" ||
    { echo "FAIL: these are elsewhere on iOS 12" >&2; exit 1; }

mkdir -p build
rm -rf build/Payload build/FilmCam.ipa
mkdir build/Payload
cp -R "$app" build/Payload/
(cd build && zip -qr FilmCam.ipa Payload && rm -rf Payload)
echo "OK: $PWD/build/FilmCam.ipa"
