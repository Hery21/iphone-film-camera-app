#!/usr/bin/env python3
"""Apple has moved symbols between libraries since iOS 12, and notes where each one was in the newer SDK:
    $ld$previous$<library>$<version>$<platform: 2 = iOS>$<from>$<until>$<symbol>$
LLVM 13's linker does not follow these notes for single symbols, so the app would look in the new place and iOS 12
would refuse to start it.

  moved-symbols.py stubs <sdk> <folder>   writes a linker stub per old library and prints their paths
  moved-symbols.py check <sdk> <nm>       reads `nm -m -u <app>` and fails on a symbol linked to the wrong library
"""
import pathlib
import re
import sys

TARGET = (12, 2)
NOTE = re.compile(r"\$ld\$previous\$([^$]+)\$[^$]*\$2\$([\d.]+)\$([\d.]+)\$(.+?)\$(?=['\s,\]]|$)", re.M)


def version(text):
    return tuple(int(part) for part in text.split('.')[:2])


def moved(sdk):
    """symbol -> the library that has it on TARGET"""
    found = {}
    for tbd in pathlib.Path(sdk).rglob('*.tbd'):
        for library, start, end, symbol in NOTE.findall(tbd.read_text(errors='ignore')):
            if version(start) <= TARGET < version(end):
                found[symbol] = library
    return found


def name(library):
    return library.rsplit('/', 1)[-1].split('.')[0]


def stubs(sdk, folder):
    libraries = {}
    for symbol, library in moved(sdk).items():
        libraries.setdefault(library, []).append(symbol)
    folder = pathlib.Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    for library, symbols in sorted(libraries.items()):
        path = folder / (name(library) + '.tbd')
        listed = '\n'.join("      - '%s'" % symbol for symbol in sorted(symbols))
        path.write_text("--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios ]\ninstall-name: '%s'\n"
                        "exports:\n  - targets: [ arm64-ios ]\n    symbols:\n%s\n...\n" % (library, listed))
        print(path)


def check(sdk, listing):
    old = moved(sdk)
    wrong = []
    for symbol, library in re.findall(r'external (\S+) \(from (\S+)\)', listing):
        if symbol in old and library != name(old[symbol]):
            wrong.append('%s: linked to %s, on iOS %d.%d it is in %s' % (symbol, library, *TARGET, name(old[symbol])))
    if wrong:
        sys.exit('\n'.join(wrong))


if __name__ == '__main__':
    if sys.argv[1] == 'stubs':
        stubs(sys.argv[2], sys.argv[3])
    else:
        check(sys.argv[2], sys.stdin.read())
