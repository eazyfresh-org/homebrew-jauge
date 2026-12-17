# Versions

Les numéros suivent [SemVer](https://semver.org/lang/fr/).

## 1.7.1

- Corrige la mise à jour vers 1.7.0, qui ne compilait pas avec les outils de développement installés par Homebrew.

## 1.7.0

- Notification quand une limite qui avait déclenché une alerte repart de zéro : tu sais quand reprendre.
- En option, un clic sur l'icône de la barre des menus ouvre le widget juste en dessous. Le menu s'ouvre alors d'un clic droit.
- Pas d'alerte la nuit, avec des heures réglables. Une alerte due pendant la pause arrive au réveil.
- Les Réglages montrent la conso finale des semaines passées (jusqu'à 6 mois) et leur moyenne.
- L'app consomme moins : chemin de Claude Code mémorisé, compte relu une fois par heure, menu construit à l'ouverture, aucune lecture écran verrouillé ou en veille, réveils du processeur regroupés.

## 1.6.1

- La fenêtre Réglages tient sur un petit écran : elle défile et se redimensionne.
- Le widget se déplace de nouveau en le faisant glisser par une zone vide.

## 1.6.0

- Le widget passe en Liquid Glass sur macOS 26 et en verre dépoli sur les versions d'avant. Il suit le mode clair ou sombre du Mac. Le bleu nuit reste disponible.
- Nouvelle fenêtre Réglages (menu « Réglages… » ou Cmd + ,) : couleur des barres, affichage compact, opacité, jauges affichées dans le widget et la barre des menus, seuils d'alerte, fréquence d'actualisation. Les réglages qui étaient dans le menu y sont regroupés.
- Raccourci ⌥⌘J pour afficher ou masquer le widget depuis n'importe quelle app. Désactivable.
- Le widget montre la courbe de la semaine, avec en pointillés un rythme régulier jusqu'à 100 %.

## 1.5.0

- Mise à jour en un clic depuis le menu : l'app lance Homebrew, puis se rouvre. Plus besoin du Terminal.
- Nouvelle alerte quand la limite approche au rythme actuel : moins d'une heure avant pour la session, moins d'un jour pour la semaine.
- La jauge se grise et le widget l'indique quand les chiffres ont plus de 15 minutes.

## 1.4.0

- Le menu affiche le compte suivi : celui connecté à Claude Code, qui peut être différent de celui de l'app Claude.
- Quand une mise à jour est disponible, elle s'affiche en gras juste au-dessus de « Vérifier les mises à jour chaque jour ».

## 1.3.0

- L'icône de la barre des menus peut s'afficher en jauges, en anneaux ou en texte (menu « Style de l'icône »).
- Quand l'app est en anglais, les dates le sont aussi, même si le Mac est réglé dans une autre langue.

## 1.2.0

- L'app est disponible en anglais. Elle suit la langue du Mac.
- Le menu propose clairement « Afficher le widget » ou « Masquer le widget ».
- L'app a une icône, visible dans Spotlight et les notifications.
- `jauge-conso --uninstall` remplace `--desinstaller`, qui marche toujours.

## 1.1.0

- Vérification quotidienne des mises à jour, avec notification et commande à copier depuis le menu. Désactivable.
- Le numéro de version s'affiche dans le menu et avec `jauge-conso --version`.
- L'ouverture au démarrage est réinscrite après chaque mise à jour.
- La commande `jauge-conso` attend la fermeture de l'ancienne version avant de lancer la nouvelle.

## 1.0

- Première version : mini-barres dans la barre des menus, widget flottant, projection et alertes à 80 % et 95 %.
