#!/bin/bash
# Publie une version : scripts/release.sh 1.2.0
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

perl -pi -e "s{(CFBundle(?:ShortVersionString|Version)</key><string>)[^<]*}{\${1}$V}" Info.plist
# La formule n'est régénérée qu'ici : entre deux versions, elle correspond toujours au dernier tag.
sed "s/@VERSION@/$V/" packaging/jauge-conso.rb > Formula/jauge-conso.rb
scripts/check-version.sh "$V"
scripts/build.sh

if [ -n "$(git status --porcelain)" ]; then
  git add Info.plist Formula/jauge-conso.rb
  git commit -m "Version $V"
fi
read -r -p "Publier v$V sur $(git remote get-url origin) ? [o/N] " OK
[ "$OK" = o ] || { echo "Rien n'est publié."; exit 1; }
git tag -a "v$V" -m "Jauge Conso $V"
git push --atomic origin main "v$V"
echo "Envoyé. GitHub teste l'installation, puis crée la release."
