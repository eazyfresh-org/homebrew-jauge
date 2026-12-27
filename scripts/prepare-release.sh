#!/bin/bash
# Prépare la version V : Info.plist, archive des sources et formule qui la télécharge.
# Crée deux commits (« Version V » puis « Formule V ») et écrit le chemin de l'archive : scripts/prepare-release.sh 1.3.0
# L'archive est jointe à la release : GitHub compte ses téléchargements, ce qui donne le nombre d'installations.
# PREBUILT=1 (sur un Mac, comme dans la CI) y ajoute l'app compilée, pour une installation sans compilation.
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:-}"
scripts/set-version.sh "$V" >&2
git diff --quiet -- Info.plist || git commit -q -m "Version $V" -- Info.plist
ARCHIVE="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jauge-conso-$V.tar.gz"
if [ "${PREBUILT:-}" = 1 ]; then
  # L'archive contient aussi l'app déjà compilée (universelle) : Homebrew l'installe sans rien compiler.
  ARCHS="arm64 x86_64" scripts/build.sh >&2
  WORK=$(mktemp -d)
  git archive --format=tar --prefix="jauge-conso-$V/" HEAD | tar -x -C "$WORK"
  mkdir -p "$WORK/jauge-conso-$V/prebuilt"
  cp -R "build/Jauge Conso.app" "$WORK/jauge-conso-$V/prebuilt/"
  COPYFILE_DISABLE=1 tar -czf "$ARCHIVE" -C "$WORK" "jauge-conso-$V"
  rm -rf "$WORK"
else
  git archive --format=tar.gz --prefix="jauge-conso-$V/" -o "$ARCHIVE" HEAD
fi
SHA=$(shasum -a 256 "$ARCHIVE" | cut -d' ' -f1)
scripts/set-version.sh "$V" "$SHA" >&2
git commit -q -m "Formule $V" -- Formula/jauge-conso.rb
echo "$ARCHIVE"
