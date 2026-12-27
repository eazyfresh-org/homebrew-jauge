# Versions

Les numéros suivent [SemVer](https://semver.org/lang/fr/). Chaque version est décrite en français, puis en anglais.
Version numbers follow [SemVer](https://semver.org/). Each version is described in French, then in English.

## 1.13.0

- **Économie d'énergie** : chaque lecture lance Claude Code, qui consomme un peu de batterie. La jauge lit maintenant deux fois moins souvent sur batterie, trois fois moins en mode Économie d'énergie, et encore deux fois moins quand tu n'utilises pas le Mac depuis 10 minutes. Dès que tu reviens, elle relit tout de suite. Option « Économiser l'énergie » dans Réglages > Général, activée par défaut.
- **Mises à jour plus rapides** : chaque version contient l'app déjà compilée (pour les Mac Apple et Intel). Homebrew n'a plus rien à compiler, l'installation et les mises à jour prennent quelques secondes au lieu d'une minute environ.

*English*

- **Energy saving**: each reading starts Claude Code, which uses a bit of battery. The gauge now reads half as often on battery, a third as often in Low Power Mode, and half as often again when you haven't used the Mac for 10 minutes. As soon as you're back, it reads right away. "Save energy" option in Settings > General, on by default.
- **Faster updates**: each version ships the app already built (for Apple silicon and Intel Macs). Homebrew has nothing to compile, so installing and updating take a few seconds instead of about a minute.

## 1.12.0

- **Signal anonyme, sur accord** : pour savoir combien de personnes utilisent la jauge, l'app peut envoyer une fois par jour un identifiant tiré au hasard et son numéro de version, rien d'autre. C'est désactivé par défaut : l'app te le demande une seule fois, et tu peux changer d'avis dans Réglages > Général (l'identifiant est alors effacé).

*English*

- **Anonymous signal, with consent**: to know how many people use the gauge, the app can send a random identifier and its version number once a day, nothing else. It's off by default: the app asks you once, and you can change your mind in Settings > General (the identifier is then deleted).

## 1.11.1

- **Le widget ne se perd plus derrière les fenêtres** quand « Toujours au premier plan » est décoché : ⌥⌘J (ou « Afficher le widget » dans le menu) le ramène devant au lieu de le masquer, et le masque seulement s'il est déjà visible.
- Nouvelle option **« Retrouver le widget avec ⌘Tab »** dans Réglages > Widget : la jauge apparaît dans ⌘Tab et le Dock, et y passer ramène le widget devant.

*English*

- **The widget no longer gets lost behind windows** when "Always on top" is off: ⌥⌘J (or "Show widget" in the menu) brings it back to the front instead of hiding it, and only hides it when it's already visible.
- New **"Find the widget with ⌘Tab"** option in Settings > Widget: the gauge shows in ⌘Tab and the Dock, and switching to it brings the widget to the front.

## 1.11.0

- **Couleurs de progression** : chaque jauge passe du vert au rouge selon ta conso (0-20 % vert, puis vert clair, jaune, orange, et rouge au-delà de 80 %). À choisir dans Réglages > Barre des menus > Couleur pour l'icône, et dans Réglages > Widget > Couleur des barres pour le widget.
- **Cadrans à aiguille** dans le widget, au lieu des barres : Réglages > Widget > « Cadrans à aiguille au lieu des barres ».

*English*

- **Progress colors**: each gauge goes from green to red with your usage (0-20% green, then light green, yellow, orange, and red above 80%). Pick it in Settings > Menu bar > Color for the icon, and in Settings > Widget > Bar color for the widget.
- **Needle dials** in the widget instead of bars: Settings > Widget > "Needle dials instead of bars".

## 1.10.1

- Homebrew télécharge maintenant Jauge Conso depuis une archive jointe à chaque release, au lieu de cloner le dépôt. L'installation est plus rapide, et le nombre de téléchargements devient visible. Rien ne change dans l'app, et aucune donnée n'est collectée.

*English*

- Homebrew now downloads Jauge Conso from an archive attached to each release, instead of cloning the repository. Installing is faster, and the download count becomes visible. Nothing changes in the app, and no data is collected.

## 1.10.0

- **Couleur de l'icône au choix** dans Réglages > Barre des menus : automatique (noir ou blanc, comme la barre), bleu, vert, violet, rose, orange, jaune, ou n'importe quelle couleur avec le sélecteur de macOS. Elle s'applique aux trois styles d'icône, et les couleurs d'alerte passent toujours devant.

*English*

- **Pick the icon color** in Settings > Menu bar: automatic (black or white, like the bar), blue, green, purple, pink, orange, yellow, or any color with the macOS color picker. It works with all three icon styles, and alert colors still take over.

## 1.9.0

- **Premier lancement guidé** : une fenêtre vérifie que Claude Code est installé, qu'il est connecté à ton abonnement et que les notifications sont autorisées, avec un bouton pour régler chaque point. Elle reste accessible depuis les Réglages (« Vérifier l'installation… ») et depuis le menu quand la lecture échoue.
- **Les erreurs viennent avec leur solution** : le widget propose « Se connecter » (le Terminal s'ouvre sur `claude auth login`, puis la jauge s'actualise seule) ou « Installer Claude Code ».
- **Un clic sur une alerte** affiche le widget (ou le popover) ; un clic sur la notification de mise à jour ouvre la fenêtre de mise à jour.
- **Le widget n'est plus jamais perdu** : il revient sur l'écran principal quand on débranche un écran, et s'aimante aux bords et aux coins quand on le lâche près d'eux.
- **Réglages en onglets** : Général, Widget, Barre des menus, Alertes, Comptes et Historique, comme les apps de macOS. La fenêtre tient sur tous les écrans.

*English*

- **Guided first launch**: a window checks that Claude Code is installed, signed in to your subscription and that notifications are allowed, with a button to fix each point. It stays available from Settings ("Check setup…") and from the menu when reading fails.
- **Errors come with their fix**: the widget offers "Sign in" (Terminal opens on `claude auth login`, then the gauge refreshes by itself) or "Install Claude Code".
- **Clicking an alert** shows the widget (or the popover); clicking the update notification opens the update window.
- **The widget is never lost**: it comes back to the main screen when a display is unplugged, and snaps to edges and corners when dropped near them.
- **Tabbed Settings**: General, Widget, Menu bar, Alerts, Accounts and History, like macOS apps. The window fits every screen.

## 1.8.0

- **Budget du jour** dans le widget : ce que tu peux encore utiliser aujourd'hui pour finir la semaine juste à 100 %.
- **Icône colorée** en option : les jauges de la barre des menus passent en orange puis en rouge aux seuils d'alerte.
- **Plusieurs comptes** : un par dossier de configuration de Claude Code (`CLAUDE_CONFIG_DIR`). Les dossiers `~/.claude-…` sont trouvés seuls, on change de compte depuis le menu, et chaque compte garde ses relevés.
- `jauge-conso --json` donne les chiffres en JSON, pour Raycast, SketchyBar ou un script.
- Liens `jauge-conso://refresh`, `show`, `hide`, `toggle` et `settings`, utilisables dans l'app Raccourcis.
- Export CSV des semaines passées et des relevés, depuis les Réglages.

*English*

- **Today's budget** in the widget: what you can still use today to end the week right at 100%.
- Optional **colored icon**: menu bar gauges turn orange then red at the alert thresholds.
- **Several accounts**: one per Claude Code configuration folder (`CLAUDE_CONFIG_DIR`). `~/.claude-…` folders are found automatically, you switch accounts from the menu, and each account keeps its own readings.
- `jauge-conso --json` prints the numbers as JSON, for Raycast, SketchyBar or a script.
- `jauge-conso://refresh`, `show`, `hide`, `toggle` and `settings` links, usable in the Shortcuts app.
- CSV export of past weeks and readings, from Settings.

## 1.7.2

- Les menus et boutons fournis par macOS (copier, coller, choix de couleur…) suivent la langue du Mac, comme le reste de l'app : français, sinon anglais. Ils restaient en français.
- La description de l'icône pour VoiceOver est traduite.

*English*

- Menus and buttons provided by macOS (copy, paste, color picker…) now follow the Mac's language, like the rest of the app: French, otherwise English. They stayed in French.
- The icon's VoiceOver description is translated.

## 1.7.1

- Corrige la mise à jour vers 1.7.0, qui ne compilait pas avec les outils de développement installés par Homebrew.

*English*

- Fixes the update to 1.7.0, which didn't build with the developer tools Homebrew uses.

## 1.7.0

- Notification quand une limite qui avait déclenché une alerte repart de zéro : tu sais quand reprendre.
- En option, un clic sur l'icône de la barre des menus ouvre le widget juste en dessous. Le menu s'ouvre alors d'un clic droit.
- Pas d'alerte la nuit, avec des heures réglables. Une alerte due pendant la pause arrive au réveil.
- Les Réglages montrent la conso finale des semaines passées (jusqu'à 6 mois) et leur moyenne.
- L'app consomme moins : chemin de Claude Code mémorisé, compte relu une fois par heure, menu construit à l'ouverture, aucune lecture écran verrouillé ou en veille, réveils du processeur regroupés.

*English*

- A notification when a limit that triggered an alert goes back to zero, so you know when to pick up again.
- Optionally, clicking the menu bar icon opens the widget right below it. The menu then opens with a right-click.
- No alerts at night, with adjustable hours. An alert due during the pause arrives in the morning.
- Settings show the final usage of past weeks (up to 6 months) and their average.
- The app uses less: Claude Code's path is remembered, the account is read once an hour, the menu is built when it opens, nothing is read while the screen is locked or asleep, and CPU wake-ups are grouped.

## 1.6.1

- La fenêtre Réglages tient sur un petit écran : elle défile et se redimensionne.
- Le widget se déplace de nouveau en le faisant glisser par une zone vide.

*English*

- The Settings window fits on a small screen: it scrolls and can be resized.
- The widget can be dragged again by an empty area.

## 1.6.0

- Le widget passe en Liquid Glass sur macOS 26 et en verre dépoli sur les versions d'avant. Il suit le mode clair ou sombre du Mac. Le bleu nuit reste disponible.
- Nouvelle fenêtre Réglages (menu « Réglages… » ou Cmd + ,) : couleur des barres, affichage compact, opacité, jauges affichées dans le widget et la barre des menus, seuils d'alerte, fréquence d'actualisation. Les réglages qui étaient dans le menu y sont regroupés.
- Raccourci ⌥⌘J pour afficher ou masquer le widget depuis n'importe quelle app. Désactivable.
- Le widget montre la courbe de la semaine, avec en pointillés un rythme régulier jusqu'à 100 %.

*English*

- The widget uses Liquid Glass on macOS 26 and frosted glass on earlier versions. It follows the Mac's light or dark mode. Night blue is still available.
- New Settings window ("Settings…" menu or Cmd + ,): bar color, compact layout, opacity, gauges shown in the widget and the menu bar, alert thresholds, refresh interval. The settings that were in the menu are now here.
- ⌥⌘J shortcut to show or hide the widget from any app. Can be turned off.
- The widget shows this week's curve, with a dotted steady pace up to 100%.

## 1.5.0

- Mise à jour en un clic depuis le menu : l'app lance Homebrew, puis se rouvre. Plus besoin du Terminal.
- Nouvelle alerte quand la limite approche au rythme actuel : moins d'une heure avant pour la session, moins d'un jour pour la semaine.
- La jauge se grise et le widget l'indique quand les chiffres ont plus de 15 minutes.

*English*

- One-click update from the menu: the app runs Homebrew, then reopens. No more Terminal.
- New alert when the limit is near at the current pace: less than an hour away for the session, less than a day for the week.
- The gauge greys out, and the widget says so, when the numbers are more than 15 minutes old.

## 1.4.0

- Le menu affiche le compte suivi : celui connecté à Claude Code, qui peut être différent de celui de l'app Claude.
- Quand une mise à jour est disponible, elle s'affiche en gras juste au-dessus de « Vérifier les mises à jour chaque jour ».

*English*

- The menu shows the account being tracked: the one signed in to Claude Code, which can differ from the Claude app's.
- When an update is available, it shows in bold right above "Check for updates daily".

## 1.3.0

- L'icône de la barre des menus peut s'afficher en jauges, en anneaux ou en texte (menu « Style de l'icône »).
- Quand l'app est en anglais, les dates le sont aussi, même si le Mac est réglé dans une autre langue.

*English*

- The menu bar icon can show gauges, rings or text ("Icon style" menu).
- When the app is in English, dates are too, even if the Mac uses another language for formats.

## 1.2.0

- L'app est disponible en anglais. Elle suit la langue du Mac.
- Le menu propose clairement « Afficher le widget » ou « Masquer le widget ».
- L'app a une icône, visible dans Spotlight et les notifications.
- `jauge-conso --uninstall` remplace `--desinstaller`, qui marche toujours.

*English*

- The app is available in English. It follows the Mac's language.
- The menu clearly offers "Show widget" or "Hide widget".
- The app has an icon, visible in Spotlight and notifications.
- `jauge-conso --uninstall` replaces `--desinstaller`, which still works.

## 1.1.0

- Vérification quotidienne des mises à jour, avec notification et commande à copier depuis le menu. Désactivable.
- Le numéro de version s'affiche dans le menu et avec `jauge-conso --version`.
- L'ouverture au démarrage est réinscrite après chaque mise à jour.
- La commande `jauge-conso` attend la fermeture de l'ancienne version avant de lancer la nouvelle.

*English*

- Daily update check, with a notification and a command to copy from the menu. Can be turned off.
- The version number shows in the menu and with `jauge-conso --version`.
- Open at login is registered again after each update.
- The `jauge-conso` command waits for the old version to quit before starting the new one.

## 1.0

- Première version : mini-barres dans la barre des menus, widget flottant, projection et alertes à 80 % et 95 %.

*English*

- First version: mini bars in the menu bar, floating widget, projection, and alerts at 80% and 95%.
