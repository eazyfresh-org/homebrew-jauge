# Jauge Conso

[![Version](https://img.shields.io/github/v/release/eazyfresh-org/homebrew-jauge?label=version&style=flat-square)](https://github.com/eazyfresh-org/homebrew-jauge/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/eazyfresh-org/homebrew-jauge/ci.yml?branch=main&label=CI&style=flat-square)](https://github.com/eazyfresh-org/homebrew-jauge/actions/workflows/ci.yml)
[![License MIT](https://img.shields.io/badge/license-MIT-yellow?style=flat-square)](LICENSE)
[![macOS 13+](https://img.shields.io/badge/macOS-13+-blue?style=flat-square)](#install)

[Français](README.md) · [Website: jauge.ilyanalouani.com](https://jauge.ilyanalouani.com/en/)

Your Claude usage in the Mac menu bar: 5-hour session, weekly limits, projection, and alerts before you hit the limit.

<p align="center">
  <img src="assets/widget-en.png" width="412" alt="The menu bar mini bars and the floating widget, showing the session, the week and the Opus limit">
</p>

*Sample values. The triangle marks elapsed time: if the bar is past it, you are using your limit faster than time goes by.*

Unofficial tool, not affiliated with Anthropic.

## Customize

On first launch, a window checks that everything is ready and offers a fix for each problem.

Open the gauge menu, then "Settings…" (Cmd + ,), organized in tabs:

- **Widget appearance**: Liquid Glass on macOS 26, frosted glass on earlier versions (both follow light or dark mode), or the original night blue.
- **Bar color** (including a green-to-red progress), **needle dials**, **compact layout**, **this week's curve** and **opacity**.
- **Which gauges** show in the widget and in the menu bar, and the icon style and color.
- **Alert thresholds** (80% and 95% by default) and **refresh interval**.
- **⌥⌘J shortcut** to show or hide the widget from anywhere.
- **Widget under the icon**: clicking the icon opens it right below, and the menu moves to right-click.
- **Reset alert** and **no alerts at night**.
- **Past weeks**: the final usage of each week and the average, exportable as CSV.
- **Today's budget**: what you can still use today to end the week right at 100%.
- **Colored icon**: gauges turn orange then red at the alert thresholds.

## Several accounts

Claude Code keeps one account per configuration folder (the `CLAUDE_CONFIG_DIR` variable). To add a work account, for example:

```bash
CLAUDE_CONFIG_DIR=~/.claude-work claude   # then /login
```

The gauge finds `~/.claude-…` folders by itself. Switch accounts from the menu ("Switch account") or in Settings, where you can also add another folder. Readings and weeks are kept separately for each account.

## Connect other tools

- `jauge-conso --json` prints the numbers as JSON: percentage, reset time, projection. Handy for Raycast, SketchyBar or a script.
- The links `jauge-conso://refresh`, `show`, `hide`, `toggle` and `settings` refresh the gauge or show the widget. In the Shortcuts app, use the "Open URLs" action.

## Install

```bash
brew install eazyfresh-org/jauge/jauge-conso
jauge-conso
```

You need macOS 13 or later, and Claude Code signed in to your subscription (`/login`).

## Update

Once a day the app checks for a new version here. When there is one, it sends a notification: open its menu, click "Version … available", then "Update".

By hand, in a terminal:

```bash
brew update && brew install eazyfresh-org/jauge/jauge-conso && jauge-conso
```

The last command matters: it replaces the running app with the new one. You can turn the check off in Settings.

## Common problems

**The widget is gone.** Click the `5h` / `7d` bars in the menu bar, then "Show widget". If you can't see the bars, the notch may be hiding them: open "Jauge Conso" with Spotlight (Cmd + Space).

**"Claude Code isn't on this Mac" or "returned no limits".** Click the widget's button ("Install Claude Code" or "Sign in"), or "Check setup…" in Settings. Otherwise, run `claude` in a terminal, sign in with `/login`, and check that `/usage` shows bars. An API key has no plan limits to show.

**The numbers look wrong.** The app reads the account Claude Code is signed in to, which can differ from the one in the Claude app. The gauge menu shows which account it follows. To change it, run `claude auth login`, then choose "Refresh".

**The gauge is greyed out.** The numbers are more than 15 minutes old (or three refreshes behind) because the app can't read them any more. The widget shows why.

**macOS blocks the app.** It isn't signed by an Apple developer. On a work Mac, a security tool may refuse it: ask the team that manages your computer.

Still stuck? [Open an issue](https://github.com/eazyfresh-org/homebrew-jauge/issues/new/choose).

## Uninstall

```bash
jauge-conso --uninstall
brew uninstall jauge-conso
```

## Data

Every 5 minutes (adjustable), except while the screen is locked, the app runs `claude -p "/usage"` and `claude auth status` on your Mac and reads the result. It doesn't read your sign-in token and sends neither your usage nor your account anywhere. Its only direct connection is the version check with the GitHub API.

If you agree (it's off by default, and the app asks you once), the gauge also sends one signal a day to stats.ilyanalouani.com: a random identifier and the version number, nothing else. It shows how many people use it. The server keeps neither your IP address nor the identifier in plain text. You can stop it in Settings > General: the identifier is then deleted.

## Contributing

See [CONTRIBUTING.en.md](CONTRIBUTING.en.md). Each merge into `main` releases the version at the top of `CHANGELOG.md` if it doesn't exist yet. GitHub then tests the install and creates the release, which notifies users. Without a new section, nothing is released.

## License

[MIT](LICENSE)
