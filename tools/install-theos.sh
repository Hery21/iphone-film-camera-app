#!/usr/bin/env bash
# Installs Theos with a Swift toolchain and the iOS 16.5 SDK in $THEOS (about 2 GB). x86-64 Linux.
# Needs: build-essential, curl, file, git, perl, rsync, xz-utils, zip.
set -euo pipefail
: "${THEOS:?set THEOS to the folder to install to}"
[ ! -e "$THEOS" ] || { echo "$THEOS exists already; use another folder" >&2; exit 1; }

git clone -q --depth 1 --recursive --shallow-submodules https://github.com/theos/theos.git "$THEOS"
curl -fsSL https://github.com/kabiroberai/swift-toolchain-linux/releases/download/v2.3.0/swift-5.8-ubuntu20.04.tar.xz |
    tar -xJ -C "$THEOS/toolchain"
git clone -q --depth 1 --filter=blob:none --sparse https://github.com/theos/sdks "$THEOS/sdks/all"
git -C "$THEOS/sdks/all" sparse-checkout set iPhoneOS16.5.sdk
mv "$THEOS/sdks/all/iPhoneOS16.5.sdk" "$THEOS/sdks/"
rm -rf "$THEOS/sdks/all"
