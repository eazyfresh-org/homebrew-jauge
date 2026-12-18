#!/bin/bash
# Copie l'app dans ~/Applications (chemin stable pour l'ouverture au démarrage) et la lance.
set -euo pipefail

case "$(defaults read -g AppleLanguages 2>/dev/null | sed -n 2p)" in
  *fr*) say() { echo "$1"; } ;;
  *)    say() { echo "$2"; } ;;
esac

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
      say "Jauge Conso est lancée : regarde la barre des menus." "Jauge Conso is running: look in the menu bar." ;;
  --print|--json|--version) exec "$SRC/Contents/MacOS/JaugeConso" "$1" ;;
  --uninstall|--desinstaller)
      stop_app
      if [ -x "$BIN" ]; then "$BIN" --unregister || true; fi
      rm -rf "$APP"
      say "App retirée. Termine avec : brew uninstall jauge-conso" "App removed. Finish with: brew uninstall jauge-conso" ;;
  *) echo "Usage: jauge-conso [--print | --json | --version | --uninstall]"; exit 1 ;;
esac
