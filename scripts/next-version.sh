#!/bin/bash
# Affiche la version à publier, d'après la première section du changelog. N'affiche rien si elle existe déjà.
set -euo pipefail
cd "$(dirname "$0")/.."
V=$(sed -n 's/^## //p' CHANGELOG.md | head -n 1)
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "La première section de CHANGELOG.md doit être du type « ## 1.3.0 », pas « ## $V »" >&2; exit 1; }
if git rev-parse -q --verify "refs/tags/v$V" >/dev/null; then exit 0; fi
LAST=$(git tag --list 'v*' | sed 's/^v//' | sort -V | tail -n 1)
if [ -n "$LAST" ] && [ "$(printf '%s\n%s\n' "$LAST" "$V" | sort -V | tail -n 1)" != "$V" ]; then
  echo "La version $V est plus ancienne que la $LAST déjà publiée" >&2; exit 1
fi
echo "$V"
