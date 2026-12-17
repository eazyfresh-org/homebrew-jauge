#!/bin/bash
# Copie l'app dans ~/Applications (chemin stable pour l'ouverture au démarrage) et la lance.
set -euo pipefail

stop_app() {
  pkill -x JaugeConso || return 0
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x JaugeConso >/dev/null || return 0
    sleep 0.3
  done
}

SRC="@APP@"
APP="$HOME/Applications/Jauge Conso.app"
BIN="$APP/Contents/MacOS/JaugeConso"
case "${1:-}" in
  "") stop_app
      mkdir -p "$HOME/Applications"
      rm -rf "$APP"
      cp -R "$SRC" "$APP"
      chmod -R u+w "$APP"
      open "$APP"
      echo "Jauge Conso est lancée : regarde la barre des menus." ;;
  --print|--version) exec "$SRC/Contents/MacOS/JaugeConso" "$1" ;;
  --desinstaller)
      stop_app
      if [ -x "$BIN" ]; then "$BIN" --unregister || true; fi
      rm -rf "$APP"
      echo "App retirée. Termine avec : brew uninstall jauge-conso" ;;
  *) echo "Usage : jauge-conso [--print | --version | --desinstaller]"; exit 1 ;;
esac
