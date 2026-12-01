# Ardoise

The slate of the day: a native macOS app to capture today's tasks in a few
seconds, each linked back to where it came from (Gmail, Slack, IntelliJ,
Herdr...), with an evening review that carries leftovers to the next working
day.

Design: `docs/superpowers/specs/2026-12-01-ardoise-design.md`.

## Keyboard shortcuts

| Action | Keys |
|---|---|
| Capture a task, from any app | ⌃⌥Space (can be changed in Réglages) |
| Add / cancel in the capture panel | ⏎ / ⎋ |
| Journée, Plus tard, Historique, Revue windows | ⌘0, ⌘L, ⌘Y, ⌘R |
| Mark done | Space or ⌘⏎ |
| Open the context (Gmail, Slack, IntelliJ, Herdr…) | ⌘O |
| Rename | ⏎ or double-click |
| Move up / down | ⌥⌘↑ / ⌥⌘↓ |
| Drop (kept in Historique) | ⌫ |
| Delete a mistaken capture | ⌘⌫ |
| Back to today (Plus tard, Historique) | ⌘T |
| Review: done, next day, later, drop | F, D, P, A |
| Undo the last change | ⌘Z |

## Build and run

```sh
swift test                      # core unit tests
scripts/bundle.sh               # builds build/Ardoise.app
open build/Ardoise.app
```

Data lives in `~/Library/Application Support/Ardoise/ardoise.json`.

## Install

```sh
scripts/install.sh              # builds, copies to /Applications, restarts Ardoise
```

Run it again to update. Tasks are kept: they live outside the app bundle.
Enable « Lancer au démarrage » in Ardoise's settings to start it at login.

## Command line

`scripts/install.sh` also links `ardoise` into `~/.local/bin`:

```sh
ardoise list                    # today's tasks: short id, [x] when done, title
ardoise list --json             # the same, for programs
ardoise done 0e06e69f           # mark done; any unique start of the id works
```

The command only reads `ardoise.json`. `done` asks the app to make the
change (through an `ardoise://done?id=` URL, launching it if needed), so the
app stays the only writer.

## One-time signing setup

macOS ties the Accessibility and Automation permissions to the app's code
signature. With the default ad hoc signature they are lost on every rebuild.
Create a stable local identity once:

1. Keychain Access → Certificate Assistant → Create a Certificate…
2. Name `Ardoise Dev`, Identity Type *Self Signed Root*, Certificate Type
   *Code Signing*.

`scripts/bundle.sh` then signs with it automatically.
