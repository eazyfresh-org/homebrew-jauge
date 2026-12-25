# Contributing

[Français](CONTRIBUTING.md)

1. Create a branch: `git switch -c my-change`
2. Change the code: `JaugeConso.swift` (reading, menu, alerts), `Widget.swift` (widget), `Reglages.swift` (Settings window, shortcut), `BarreDesMenus.swift` (icon), `Comptes.swift` (several accounts), `Lecture.swift` (reading through Claude Code), `Accueil.swift` (welcome window, fixes, widget position), `Statistiques.swift` (anonymous signal, with consent) and `Demarrage.swift` (tests, command options, `--json`).
3. Check that it builds: `scripts/build.sh`
4. Try it: `open "build/Jauge Conso.app"` (quit the installed version from its menu first)
5. Describe your change in `CHANGELOG.md`, under the next version, in French then in English.
6. Push your branch and open a PR: `git push -u origin my-change`

**Good to know**

- The code and its comments are in French. Every text shown exists in two languages: `tr("français", "English")`.
- Edit the Homebrew formula in `packaging/jauge-conso.rb`, never in `Formula/`: that file is generated on release.
- **Adding a section at the top of `CHANGELOG.md` (`## 1.4.0`) releases that version as soon as it's merged.** Without a new section, nothing is released.
- Don't change the version number anywhere else: the release does it.
- Each release attaches a source archive, which Homebrew downloads. Its counter gives the number of installs and updates per version: `gh api repos/eazyfresh-org/homebrew-jauge/releases --jq '.[] | "\(.tag_name) \(.assets[0].download_count // 0)"'`.
- Homebrew builds with the Command Line Tools, without Xcode: don't use SwiftUI macros (`@State`, `@Observable`, `#Preview`). CI checks this.
- The app must never read a sign-in token or send usage anywhere. The only thing allowed out is the daily signal in `Statistiques.swift`, with consent, carrying a random identifier and the version: don't add anything to it.

A PR is merged when the `build` check is green and it is approved.

## The website

The presentation website [jauge.ilyanalouani.com](https://jauge.ilyanalouani.com/en/) lives in `site/`: plain HTML and CSS, a French page (`site/public/index.html`) and an English one (`site/public/en/index.html`), to keep in sync. To preview it locally: `cd site && npm ci && npm run dev`. Every merge into `main` that touches `site/` redeploys it (`site.yml` workflow), without publishing an app version. The `site/` folder isn't in the archive Homebrew downloads.
