#!/bin/bash
# Compile l'app dans build/, ferme celle qui tourne et lance la nouvelle.
# Le bundle est nécessaire : sans Info.plist, notifications et ouverture au démarrage ne marchent pas.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh

APP="build/Jauge Conso.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/JaugeConso "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
cp AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"

pkill -x JaugeConso || true
while pgrep -x JaugeConso >/dev/null; do sleep 0.3; done
open "$APP"
