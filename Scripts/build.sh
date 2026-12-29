#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/.build/Pang.app"
icons="$PWD/.build/Pang.iconset"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$icons"
cp Resources/Info.plist "$app/Contents/"
swift Scripts/Icon.swift "$icons"
iconutil -c icns "$icons" -o "$app/Contents/Resources/Pang.icns"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx15.0" Sources/*.swift -o "$app/Contents/MacOS/Pang"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ "${1:-}" == --install ]]; then
    dest="$HOME/Applications/Pang.app"
    if pgrep -x -u "$(id -u)" Pang >/dev/null; then
        echo 'Avslutt Pang fra menyen i appen før du installerer på nytt.' >&2
        exit 1
    fi
    if [[ -e "$dest" && "$(defaults read "$dest/Contents/Info" CFBundleIdentifier)" != no.thomastorkildsen.Pang ]]; then
        echo "Det finnes allerede en annen app på $dest." >&2
        exit 1
    fi
    mkdir -p "$HOME/Applications"
    ditto "$app" "$dest"
    codesign --verify --strict "$dest"
    open "$dest"
else
    echo "$app"
fi
