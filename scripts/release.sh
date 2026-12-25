#!/bin/bash
# Publie une version à la main, si la publication automatique est en panne : scripts/release.sh 1.2.0
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:-}"
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage : scripts/release.sh 1.2.0"; exit 1; }
[ "$(git branch --show-current)" = main ] || { echo "Passe sur la branche main."; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Commite tes changements d'abord."; exit 1; }
git fetch --tags origin main
git merge-base --is-ancestor origin/main HEAD || { echo "Ta branche est en retard : git pull --rebase"; exit 1; }
if git rev-parse -q --verify "refs/tags/v$V" >/dev/null; then echo "Le tag v$V existe déjà."; exit 1; fi
grep -qxF "## $V" CHANGELOG.md || { echo "Ajoute une section « ## $V » dans CHANGELOG.md."; exit 1; }

command -v gh >/dev/null || { echo "Installe GitHub CLI d'abord : brew install gh"; exit 1; }

scripts/build.sh
ARCHIVE=$(scripts/prepare-release.sh "$V")
read -r -p "Publier v$V sur $(git remote get-url origin) ? [o/N] " OK
[ "$OK" = o ] || { echo "Rien n'est publié. Pour annuler les commits : git reset --hard origin/main"; exit 1; }
git tag -a "v$V" -m "Jauge Conso $V"
git push --atomic origin main "v$V"
awk -v v="## $V" '$0==v{f=1;next} /^## /{f=0} f' CHANGELOG.md > "${TMPDIR:-/tmp}/notes-$V.md"
gh release create "v$V" "$ARCHIVE" --verify-tag --prerelease --title "Jauge Conso $V" --notes-file "${TMPDIR:-/tmp}/notes-$V.md"
echo "Envoyé. GitHub teste l'installation, puis rend la release publique comme dernière version."
