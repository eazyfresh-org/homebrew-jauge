# Jauge Conso

[![Version](https://img.shields.io/github/v/release/eazyfresh-org/homebrew-jauge?label=version&style=flat-square)](https://github.com/eazyfresh-org/homebrew-jauge/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/eazyfresh-org/homebrew-jauge/ci.yml?branch=main&label=CI&style=flat-square)](https://github.com/eazyfresh-org/homebrew-jauge/actions/workflows/ci.yml)
[![Licence MIT](https://img.shields.io/badge/licence-MIT-yellow?style=flat-square)](LICENSE)
[![macOS 13+](https://img.shields.io/badge/macOS-13+-blue?style=flat-square)](#installer)

[English](README.en.md) · [Site : jauge.ilyanalouani.com](https://jauge.ilyanalouani.com)

Ta consommation Claude dans la barre des menus du Mac : session de 5 h, limites hebdomadaires, projection et alertes avant la limite.

<p align="center">
  <img src="assets/widget-fr.png" width="412" alt="Les mini-barres de la barre des menus et le widget flottant, avec la session, la semaine et la limite Opus">
</p>

*Valeurs d'exemple. Le triangle marque le temps écoulé : si la barre le dépasse, tu consommes plus vite que le temps ne passe.*

Outil non officiel, sans lien avec Anthropic.

## Personnaliser

Au premier lancement, une fenêtre vérifie que tout est prêt et propose la solution de chaque problème.

Menu de la jauge, puis « Réglages… » (Cmd + ,), rangés en onglets :

- **Apparence du widget** : Liquid Glass sur macOS 26, verre dépoli sur les versions d'avant (les deux suivent le mode clair ou sombre), ou le bleu nuit d'origine.
- **Couleur des barres** (dont une progression du vert au rouge), **cadrans à aiguille**, **affichage compact**, **courbe de la semaine** et **opacité**.
- **Jauges affichées** dans le widget et dans la barre des menus, style et couleur de l'icône.
- **Seuils d'alerte** (80 % et 95 % par défaut) et **fréquence d'actualisation**.
- **Raccourci ⌥⌘J** pour afficher ou masquer le widget de n'importe où.
- **Widget sous l'icône** : un clic sur l'icône l'ouvre juste en dessous, le menu passe au clic droit.
- **Alerte de remise à zéro** et **pas d'alerte la nuit**.
- **Semaines passées** : la conso finale de chaque semaine et la moyenne, exportables en CSV.
- **Budget du jour** : ce que tu peux encore utiliser aujourd'hui pour finir la semaine juste à 100 %.
- **Icône colorée** : les jauges passent en orange puis en rouge aux seuils d'alerte.

## Plusieurs comptes

Claude Code garde un compte par dossier de configuration (variable `CLAUDE_CONFIG_DIR`). Pour ajouter un compte de travail, par exemple :

```bash
CLAUDE_CONFIG_DIR=~/.claude-travail claude   # puis /login
```

La jauge trouve seule les dossiers `~/.claude-…`. Change de compte depuis le menu (« Changer de compte ») ou dans les Réglages, qui permettent aussi d'ajouter un autre dossier. Relevés et semaines sont gardés à part pour chaque compte.

## Brancher sur d'autres outils

- `jauge-conso --json` donne les chiffres en JSON : pourcentage, remise à zéro, projection. Pratique pour Raycast, SketchyBar ou un script.
- Les liens `jauge-conso://refresh`, `show`, `hide`, `toggle` et `settings` actualisent la jauge ou affichent le widget. Dans l'app Raccourcis, utilise l'action « Ouvrir les URL ».

## Installer

```bash
brew install eazyfresh-org/jauge/jauge-conso
jauge-conso
```

Prérequis : macOS 13 ou plus, et Claude Code connecté à ton abonnement (`/login`).

## Mettre à jour

Une fois par jour, l'app regarde si une nouvelle version est publiée ici. Si oui, elle envoie une notification : ouvre son menu, clique sur « Version … disponible », puis « Mettre à jour ».

À la main, dans un terminal :

```bash
brew update && brew install eazyfresh-org/jauge/jauge-conso && jauge-conso
```

La dernière commande est nécessaire : elle remplace l'app en cours par la nouvelle. La vérification se désactive dans les réglages.

## Problèmes fréquents

**Le widget a disparu.** Clique sur les barres `5h` / `7j` dans la barre des menus, puis sur « Afficher le widget ». Si tu ne vois pas les barres, l'encoche les cache peut-être : ouvre « Jauge Conso » avec Spotlight (Cmd + Espace).

**« Claude Code est introuvable » ou « ne renvoie pas de limites ».** Clique sur le bouton du widget (« Installer Claude Code » ou « Se connecter »), ou sur « Vérifier l'installation… » dans les Réglages. Sinon, lance `claude` dans un terminal, connecte-toi avec `/login`, puis vérifie que `/usage` affiche des barres. Une clé API n'a pas de limites d'abonnement à afficher.

**Les chiffres ne sont pas ceux attendus.** L'app lit le compte connecté à Claude Code, qui peut être différent de celui de l'app Claude. Le menu de la jauge affiche le compte suivi. Pour en changer : `claude auth login`, puis « Actualiser ».

**La jauge est grisée.** Les chiffres ont plus de 15 minutes (ou trois actualisations manquées), car l'app n'arrive plus à les lire. Le widget affiche la raison.

**macOS bloque l'app.** Elle n'est pas signée par un développeur Apple. Sur un Mac d'entreprise, un outil de sécurité peut la refuser : vois avec l'équipe qui gère ton poste.

Toujours bloqué ? [Ouvre une issue](https://github.com/eazyfresh-org/homebrew-jauge/issues/new/choose).

## Désinstaller

```bash
jauge-conso --uninstall
brew uninstall jauge-conso
```

## Données

Toutes les 5 minutes (réglable), sauf écran verrouillé, l'app lance `claude -p "/usage"` et `claude auth status` sur ton Mac et lit le résultat. Elle ne lit pas ton jeton de connexion et n'envoie ni ta consommation ni ton compte ailleurs. Sa seule connexion directe est la vérification de version auprès de l'API GitHub.

Si tu l'acceptes (c'est désactivé par défaut, et l'app te le demande une fois), la jauge envoie aussi un signal par jour à stats.ilyanalouani.com : un identifiant tiré au hasard et le numéro de version, rien d'autre. Ça sert à savoir combien de personnes l'utilisent. Le serveur ne garde ni ton adresse IP ni l'identifiant en clair. Tu peux l'arrêter dans Réglages > Général : l'identifiant est alors effacé.

## Participer

Voir [CONTRIBUTING.md](CONTRIBUTING.md). Chaque fusion dans `main` publie la version en tête de `CHANGELOG.md` si elle n'existe pas encore. GitHub teste alors l'installation et crée la release, qui prévient les utilisateurs. Sans nouvelle section, rien n'est publié.

## Licence

[MIT](LICENSE)
