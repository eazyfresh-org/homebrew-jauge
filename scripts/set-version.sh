#!/bin/bash
# Écrit une version dans Info.plist et régénère la formule : scripts/set-version.sh 1.3.0
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:-}"
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version attendue sous la forme 1.3.0"; exit 1; }
perl -pi -e "s{(CFBundle(?:ShortVersionString|Version)</key><string>)[^<]*}{\${1}$V}" Info.plist
# La formule n'est régénérée qu'ici : entre deux versions, elle correspond toujours au dernier tag.
sed "s/@VERSION@/$V/" packaging/jauge-conso.rb > Formula/jauge-conso.rb
scripts/check-version.sh "$V"
