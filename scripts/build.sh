#!/bin/bash
# Compile « build/Jauge Conso.app » et lance ses tests. Utilisé aussi par Homebrew.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="build/Jauge Conso.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macos13.0" \
  JaugeConso.swift Widget.swift Reglages.swift -o "$APP/Contents/MacOS/JaugeConso"
plutil -lint -s Info.plist
cp Info.plist "$APP/Contents/Info.plist"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
"$APP/Contents/MacOS/JaugeConso" --selftest
echo "Compilation et tests OK : $APP"
