# Jauge Conso

[![Version](https://img.shields.io/github/v/release/eazyfresh-org/homebrew-jauge?label=version&style=flat-square)](https://github.com/eazyfresh-org/homebrew-jauge/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/eazyfresh-org/homebrew-jauge/ci.yml?branch=main&label=CI&style=flat-square)](https://github.com/eazyfresh-org/homebrew-jauge/actions/workflows/ci.yml)
[![Licence MIT](https://img.shields.io/badge/licence-MIT-yellow?style=flat-square)](LICENSE)
[![macOS 13+](https://img.shields.io/badge/macOS-13+-blue?style=flat-square)](#installer)

Ta consommation Claude dans la barre des menus du Mac : session de 5 h, limites hebdomadaires, projection et alertes à 80 % et 95 %. Outil non officiel, sans lien avec Anthropic.

<p align="center">
  <img src="assets/widget.png" alt="Widget flottant de Jauge Conso" width="414">
</p>

## Installer

```bash
brew install eazyfresh-org/jauge/jauge-conso
jauge-conso
```

Prérequis : macOS 13 ou plus, et Claude Code connecté à ton abonnement (`/login`).

## Mettre à jour

Une fois par jour, l'app regarde si une nouvelle version est publiée ici. Si oui, elle envoie une notification et son menu propose la commande à copier :

```bash
brew update && brew install eazyfresh-org/jauge/jauge-conso && jauge-conso
```

La dernière commande est nécessaire : elle remplace l'app en cours par la nouvelle. La vérification se désactive dans le menu.

## Désinstaller

```bash
jauge-conso --desinstaller
brew uninstall jauge-conso
```

## Données

Toutes les 5 minutes, l'app lance `claude -p "/usage"` sur ton Mac et lit le résultat. Elle ne lit pas ton jeton de connexion et n'envoie ta consommation nulle part. Sa seule connexion directe est la vérification de version auprès de l'API GitHub. Si la lecture échoue, `jauge-conso --print` affiche l'erreur.

## Développer

```bash
scripts/build.sh                  # compile et lance les tests dans build/
build/JaugeConso --print          # lit ta consommation une fois
scripts/dev.sh                    # remplace l'app en cours par celle de build/
scripts/release.sh 1.2.0          # publie une version
```

Pour publier : décris la version dans `CHANGELOG.md` sous un titre `## 1.2.0`, commite, puis lance `scripts/release.sh`. Le tag déclenche un test d'installation complet sur GitHub, qui crée la release s'il réussit. C'est cette release qui prévient les utilisateurs.

Chaque push sur `main` et chaque pull request passent par la CI : compilation et tests sur macOS, SwiftLint, vérification de la formule, ShellCheck sur les scripts et [zizmor](https://docs.zizmor.sh) sur les workflows. Les failles se signalent en privé, voir [SECURITY.md](SECURITY.md).

## Licence

[MIT](LICENSE)
