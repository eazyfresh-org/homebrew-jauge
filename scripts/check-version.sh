#!/bin/bash
# Vérifie que le plist, la formule et le changelog annoncent la même version.
set -euo pipefail
cd "$(dirname "$0")/.."
V=$(sed -n 's/.*CFBundleShortVersionString<\/key><string>\(.*\)<\/string>.*/\1/p' Info.plist)
[ "${1:-$V}" = "$V" ] || { echo "Info.plist annonce $V, pas $1"; exit 1; }
grep -qF -e "tag: \"v$V\"" -e "/download/v$V/jauge-conso-$V.tar.gz" Formula/jauge-conso.rb || { echo "La formule ne pointe pas vers v$V"; exit 1; }
grep -qxF "## $V" CHANGELOG.md || { echo "CHANGELOG.md n'a pas de section « ## $V »"; exit 1; }
echo "Version $V cohérente"
