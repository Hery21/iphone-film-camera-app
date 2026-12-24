#!/usr/bin/env bash
# Installs FilmCam on the USB-connected iPhone 5s. The app is built by GitHub Actions (Swift needs Xcode).
#
#   ./deploy.sh                   newest successful build of this branch, signed by xtool (free Apple ID, 7 days)
#   ./deploy.sh --jailbroken      the same build as it is; needs AppSync Unified on the phone
#   ./deploy.sh [...] FilmCam.ipa a file you already have
set -euo pipefail
cd "$(dirname "$0")"

jailbroken=
ipa=
for arg in "$@"; do
    case "$arg" in
        --jailbroken) jailbroken=1 ;;
        -*) echo "unknown option $arg" >&2; exit 2 ;;
        *) ipa=$arg ;;
    esac
done

# Other devices may be plugged in too: always pick the iPhone 5s.
phone=
for udid in $(idevice_id -l); do
    case "$(ideviceinfo -u "$udid" -k ProductType 2>/dev/null)" in iPhone6,[12]) phone=$udid ;; esac
done
[ -n "$phone" ] || { echo "No iPhone 5s found over USB. Plug it in, unlock it and tap Trust." >&2; exit 1; }

if [ -z "$ipa" ]; then
    branch=$(git branch --show-current)
    run=$(gh run list --workflow build.yml --branch "$branch" --status success --limit 1 \
        --json databaseId --jq '.[0].databaseId // empty')
    [ -n "$run" ] || { echo "No successful build of $branch on GitHub yet." >&2; exit 1; }
    rm -rf build/ipa
    gh run download "$run" --name FilmCam-ipa --dir build/ipa
    ipa=build/ipa/FilmCam.ipa
fi

if [ -n "$jailbroken" ]; then
    ideviceinstaller -u "$phone" install "$ipa"
else
    xtool install --udid "$phone" "$ipa"
fi
