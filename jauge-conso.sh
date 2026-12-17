#!/bin/bash
# Copie l'app dans ~/Applications (chemin stable pour l'ouverture au démarrage) et la lance.
set -euo pipefail
SRC="@APP@"
APP="$HOME/Applications/Jauge Conso.app"
BIN="$APP/Contents/MacOS/JaugeConso"
case "${1:-}" in
  "") pkill -x JaugeConso || true
      mkdir -p "$HOME/Applications"
      rm -rf "$APP"
      cp -R "$SRC" "$APP"
      chmod -R u+w "$APP"
      open "$APP"
      echo "Jauge Conso est lancée : regarde la barre des menus." ;;
  --print) exec "$SRC/Contents/MacOS/JaugeConso" --print ;;
  --desinstaller)
      pkill -x JaugeConso || true
      if [ -x "$BIN" ]; then "$BIN" --unregister || true; fi
      rm -rf "$APP"
      echo "App retirée. Termine avec : brew uninstall jauge-conso" ;;
  *) echo "Usage : jauge-conso [--print | --desinstaller]"; exit 1 ;;
esac
