# Ardoise

The slate of the day: a native macOS app to capture today's tasks in a few
seconds, each linked back to where it came from (Gmail, Slack, IntelliJ,
Herdr...), with an evening review that carries leftovers to the next working
day.

Design: `docs/superpowers/specs/2026-12-01-ardoise-design.md`.

## Utilisation

| Action | Raccourci |
|---|---|
| Noter une tâche, depuis n'importe quelle app | ⌃⌥Espace (modifiable dans les Réglages) |
| Ajouter / annuler dans le panneau de capture | ⏎ / ⎋ |
| Journée, Plus tard, Historique, Revue | ⌘0, ⌘L, ⌘Y, ⌘R |
| Marquer comme faite | Espace ou ⌘⏎ |
| Ouvrir le contexte (Gmail, Slack, IntelliJ, Herdr…) | ⌘O |
| Renommer | ⏎ ou double-clic |
| Monter / descendre | ⌥⌘↑ / ⌥⌘↓ |
| Supprimer (journée), abandonner (Plus tard) | ⌫ |
| Remettre dans la journée (Plus tard) | ⌘T |
| Revue : faite, demain, plus tard, abandonner | F, D, P, A |
| Annuler la dernière action | ⌘Z |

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

## One-time signing setup

macOS ties the Accessibility and Automation permissions to the app's code
signature. With the default ad hoc signature they are lost on every rebuild.
Create a stable local identity once:

1. Keychain Access → Certificate Assistant → Create a Certificate…
2. Name `Ardoise Dev`, Identity Type *Self Signed Root*, Certificate Type
   *Code Signing*.

`scripts/bundle.sh` then signs with it automatically.
