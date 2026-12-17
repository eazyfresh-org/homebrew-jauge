# Jauge Conso

[Français](README.md)

Your Claude usage in the Mac menu bar: 5-hour session, weekly limits, projection, and alerts at 80% and 95%.

<img src="docs/apercu-en.png" width="356" alt="The menu bar mini bars and the floating widget, showing the session, the week and the Opus limit">

*Sample values. The triangle marks elapsed time: if the bar is past it, you are using your limit faster than time goes by.*

Unofficial tool, not affiliated with Anthropic.

## Install

```bash
brew install eazyfresh-org/jauge/jauge-conso
jauge-conso
```

You need macOS 13 or later, and Claude Code signed in to your subscription (`/login`).

## Update

Once a day the app checks for a new version here. When there is one, it sends a notification and its menu offers the command to copy:

```bash
brew update && brew install eazyfresh-org/jauge/jauge-conso && jauge-conso
```

The last command matters: it replaces the running app with the new one. You can turn the check off in the menu.

## Common problems

**The widget is gone.** Click the `5h` / `7d` bars in the menu bar, then "Show widget". If you can't see the bars, the notch may be hiding them: open "Jauge Conso" with Spotlight (Cmd + Space).

**"Claude Code isn't on this Mac" or "returned no limits".** Run `claude` in a terminal, sign in with `/login`, and check that `/usage` shows bars. An API key has no plan limits to show.

**The numbers look wrong.** The app reads the account Claude Code is signed in to, which can differ from the one in the Claude app. `jauge-conso --print` shows what it reads.

**macOS blocks the app.** It isn't signed by an Apple developer. On a work Mac, a security tool may refuse it: ask the team that manages your computer.

Still stuck? [Open an issue](https://github.com/eazyfresh-org/homebrew-jauge/issues/new/choose).

## Uninstall

```bash
jauge-conso --uninstall
brew uninstall jauge-conso
```

## Data

Every 5 minutes the app runs `claude -p "/usage"` on your Mac and reads the result. It doesn't read your sign-in token and sends your usage nowhere. Its only direct connection is the version check with the GitHub API.

## Licence

[MIT](LICENSE)
