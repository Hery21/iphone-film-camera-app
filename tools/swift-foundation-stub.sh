#!/usr/bin/env bash
# Prints a linker stub for libswiftFoundation as it is before iOS 16, from the notes Apple left in the newer SDK:
#   $ld$previous$<library>$<version>$<platform: 2 = iOS>$<from>$<until>$<symbol>$
# LLVM 13's linker does not follow these notes for single symbols.
set -euo pipefail
echo "--- !tapi-tbd"
echo "tbd-version: 4"
echo "targets: [ arm64-ios ]"
echo "install-name: '/usr/lib/swift/libswiftFoundation.dylib'"
echo "exports:"
echo "  - targets: [ arm64-ios ]"
echo "    symbols:"
grep -oE "[$]ld[$]previous[$]/usr/lib/swift/libswiftFoundation.dylib[$]1.0.0[$]2[$][^ ',]+" \
    "$1/System/Library/Frameworks/Foundation.framework/Foundation.tbd" |
    sed -E "s/^([$][^$]*){2}([$][^$]*){5}[$](.*)[$]$/      - '\3'/"
echo "..."
