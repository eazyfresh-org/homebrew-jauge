#!/bin/bash
# Compile « build/Jauge Conso.app » et lance ses tests. Utilisé aussi par Homebrew.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="build/Jauge Conso.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
BIN="$APP/Contents/MacOS/JaugeConso"
# ARCHS="arm64 x86_64" : app universelle, pour les Mac Apple et Intel (celle jointe aux releases).
read -ra archs <<< "${ARCHS:-$(uname -m)}"
if [ "${#archs[@]}" -eq 1 ]; then
  swiftc -O -swift-version 5 -parse-as-library -target "${archs[0]}-apple-macos13.0" ./*.swift -o "$BIN"
else
  slices=()
  for arch in "${archs[@]}"; do
    swiftc -O -swift-version 5 -parse-as-library -target "$arch-apple-macos13.0" ./*.swift -o "build/JaugeConso-$arch"
    slices+=("build/JaugeConso-$arch")
  done
  lipo -create "${slices[@]}" -output "$BIN"
  rm -f "${slices[@]}"
fi
plutil -lint -s Info.plist
cp Info.plist "$APP/Contents/Info.plist"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
"$APP/Contents/MacOS/JaugeConso" --selftest
echo "Compilation et tests OK : $APP"
