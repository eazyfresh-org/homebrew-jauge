#!/bin/bash
# Écrit une version dans Info.plist : scripts/set-version.sh 1.3.0
# Avec l'empreinte de l'archive en plus, régénère aussi la formule : scripts/set-version.sh 1.3.0 <sha256>
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:-}"
SHA="${2:-}"
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version attendue sous la forme 1.3.0"; exit 1; }
perl -pi -e "s{(CFBundle(?:ShortVersionString|Version)</key><string>)[^<]*}{\${1}$V}" Info.plist
[ -z "$SHA" ] && exit 0
[[ "$SHA" =~ ^[0-9a-f]{64}$ ]] || { echo "Empreinte SHA-256 attendue"; exit 1; }
# La formule n'est régénérée qu'ici : entre deux versions, elle correspond toujours au dernier tag.
sed -e "s/@VERSION@/$V/g" -e "s/@SHA256@/$SHA/" packaging/jauge-conso.rb > Formula/jauge-conso.rb
scripts/check-version.sh "$V"
