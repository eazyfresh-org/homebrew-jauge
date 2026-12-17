# Jauge Conso

Ta consommation Claude dans la barre des menus du Mac : session de 5 h, limites hebdomadaires, projection et alertes à 80 % et 95 %. Outil non officiel, sans lien avec Anthropic.

## Installer

```bash
brew install eazyfresh-org/jauge/jauge-conso
jauge-conso
```

Prérequis : macOS 13 ou plus, et Claude Code connecté à ton abonnement (`/login`).

## Mettre à jour

```bash
brew upgrade jauge-conso
jauge-conso
```

## Désinstaller

```bash
jauge-conso --desinstaller
brew uninstall jauge-conso
```

## Données

Toutes les 5 minutes, l'app lance `claude -p "/usage"` sur ton Mac et lit le résultat. Elle ne lit pas ton jeton de connexion et n'envoie rien ailleurs. Si la lecture échoue, `jauge-conso --print` affiche l'erreur.
