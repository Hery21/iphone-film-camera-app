#!/usr/bin/env bash
# Signs FilmCam with xtool (free Apple ID: lasts 7 days) and installs it on the USB-connected iPhone 5s.
#
#   ./deploy.sh               the newest successful build of this branch, from GitHub
#   ./deploy.sh FilmCam.ipa   a file you have, for example from ./build-ipa.sh
set -euo pipefail
cd "$(dirname "$0")"
ipa=${1:-}

# Other devices may be plugged in too: always pick the iPhone 5s.
phone=
for udid in $(idevice_id -l); do
    case "$(ideviceinfo -u "$udid" -k ProductType 2>/dev/null)" in iPhone6,[12]) phone=$udid ;; esac
done
[ -n "$phone" ] || { echo "No iPhone 5s found over USB. Plug it in, unlock it and tap Trust." >&2; exit 1; }

if [ -z "$ipa" ]; then
    branch=$(git branch --show-current)
    run=$(gh run list --workflow ipa.yml --branch "$branch" --status success --limit 1 \
        --json databaseId --jq '.[0].databaseId // empty')
    [ -n "$run" ] || { echo "No successful build of $branch on GitHub yet." >&2; exit 1; }
    rm -rf build/download
    gh run download "$run" --name FilmCam-ipa --dir build/download
    ipa=build/download/FilmCam.ipa
fi

xtool install --udid "$phone" --usb "$ipa"
