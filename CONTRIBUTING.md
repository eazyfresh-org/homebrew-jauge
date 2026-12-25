# Contribuer

[English](CONTRIBUTING.en.md)

1. Crée une branche : `git switch -c ma-modif`
2. Modifie le code : `JaugeConso.swift` (lecture, menu, alertes), `Widget.swift` (widget), `Reglages.swift` (fenêtre Réglages, raccourci), `BarreDesMenus.swift` (icône), `Comptes.swift` (plusieurs comptes), `Lecture.swift` (lecture via Claude Code), `Accueil.swift` (fenêtre d'accueil, solutions, position du widget), `Statistiques.swift` (signal anonyme, sur accord) et `Demarrage.swift` (tests, options de la commande, `--json`).
3. Vérifie que ça compile : `scripts/build.sh`
4. Essaie-la : `open "build/Jauge Conso.app"` (quitte d'abord la version installée depuis son menu)
5. Décris ton changement dans `CHANGELOG.md`, sous la prochaine version, en français puis en anglais.
6. Pousse ta branche et ouvre une PR : `git push -u origin ma-modif`

**À savoir**

- Chaque texte affiché existe en deux langues : `tr("français", "English")`.
- Homebrew compile avec les Command Line Tools, sans Xcode : pas de macro SwiftUI (`@State`, `@Observable`, `#Preview`). La CI le vérifie.
- Modifie la formule Homebrew dans `packaging/jauge-conso.rb`, jamais dans `Formula/` : ce fichier est généré à la publication.
- **Ajouter une section en tête de `CHANGELOG.md` (`## 1.4.0`) publie cette version dès la fusion.** Sans nouvelle section, rien n'est publié.
- Ne change pas le numéro de version ailleurs : la publication s'en charge.
- Chaque release joint une archive des sources, que Homebrew télécharge. Son compteur donne le nombre d'installations et de mises à jour par version : `gh api repos/eazyfresh-org/homebrew-jauge/releases --jq '.[] | "\(.tag_name) \(.assets[0].download_count // 0)"'`.
- L'app ne doit jamais lire de jeton de connexion ni envoyer la consommation ailleurs. Le seul envoi permis est le signal quotidien de `Statistiques.swift`, sur accord, avec un identifiant au hasard et la version : n'y ajoute rien.

Une PR est fusionnée quand le contrôle `build` est vert et qu'elle est approuvée.

## Le site

Le site de présentation [jauge.ilyanalouani.com](https://jauge.ilyanalouani.com) est dans `site/` : du HTML et du CSS sans framework, une page française (`site/public/index.html`) et une anglaise (`site/public/en/index.html`), à garder en phase. Pour le voir en local : `cd site && npm ci && npm run dev`. Chaque fusion dans `main` qui touche `site/` le redéploie (workflow `site.yml`), sans publier de version de l'app. Le dossier `site/` n'est pas dans l'archive téléchargée par Homebrew.
