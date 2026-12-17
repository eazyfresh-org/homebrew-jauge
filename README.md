# Jauge Conso

Ta consommation Claude dans la barre des menus du Mac : session de 5 h, limites hebdomadaires, projection et alertes à 80 % et 95 %. Outil non officiel, sans lien avec Anthropic.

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
scripts/release.sh 1.2.0          # publie une version
```

Pour publier : décris la version dans `CHANGELOG.md` sous un titre `## 1.2.0`, commite, puis lance `scripts/release.sh`. Le tag déclenche un test d'installation complet sur GitHub, qui crée la release s'il réussit. C'est cette release qui prévient les utilisateurs.

## Licence

[MIT](LICENSE)
