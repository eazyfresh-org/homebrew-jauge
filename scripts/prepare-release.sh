#!/bin/bash
# Prépare la version V : Info.plist, archive des sources et formule qui la télécharge.
# Crée deux commits (« Version V » puis « Formule V ») et écrit le chemin de l'archive : scripts/prepare-release.sh 1.3.0
# L'archive est jointe à la release : GitHub compte ses téléchargements, ce qui donne le nombre d'installations.
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:-}"
scripts/set-version.sh "$V" >&2
git diff --quiet -- Info.plist || git commit -q -m "Version $V" -- Info.plist
ARCHIVE="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jauge-conso-$V.tar.gz"
git archive --format=tar.gz --prefix="jauge-conso-$V/" -o "$ARCHIVE" HEAD
SHA=$(shasum -a 256 "$ARCHIVE" | cut -d' ' -f1)
scripts/set-version.sh "$V" "$SHA" >&2
git commit -q -m "Formule $V" -- Formula/jauge-conso.rb
echo "$ARCHIVE"
