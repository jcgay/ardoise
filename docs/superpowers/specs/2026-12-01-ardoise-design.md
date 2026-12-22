# Ardoise: design

Date: 2026-12-01

## Intent

Ardoise ("the slate", like the chalkboard menu of the day in a restaurant) is a
native macOS app to jot down the tasks of the day in a few seconds, without
leaving what you are doing, each task keeping a link back to where it came from
(the Gmail thread, the Slack message, the IntelliJ file, the Herdr workspace).

Most tasks are self-generated: reading a Slack message, coding in Herdr or
IntelliJ, reading a mail in Gmail web, the user thinks "I have to do X" and
notes it. If capturing costs more than ~5 seconds it does not happen, and the
task stays in their head or in an open tab. The link back matters because the
task alone ("answer Paul") is useless without the thread it refers to.

At the end of the day, unfinished tasks are reviewed and either carried over
to tomorrow, parked for later, or dropped.

Single user (the author), single Mac. No iPhone (the user has an Android
phone), so no Apple sync story.

## Goals

- Global shortcut opens a floating capture panel from anywhere; type, Enter,
  gone.
- The panel guesses the context of the frontmost app automatically; the user
  can edit or remove it before validating.
- A main window showing today's tasks as a simple reorderable list.
- An evening review to triage unfinished tasks; if skipped, it is offered the
  next morning.
- A "Later" list and a per-day history of done/dropped tasks.

## Non-goals (v1)

- Times, scheduling, priorities, tags, sub-tasks, natural-language dates.
- Separate inbox: captures go straight to today.
- Sync, iCloud, multi-device, mobile.
- Integrations that pull tasks from services (Slack, Gmail, Jira APIs).
- Distribution (App Store, notarization): it is built and run locally.

## Anti-goals

- Capture slower than ~5 seconds, or needing the mouse.
- Context detection that blocks or delays the panel (a slow AppleScript must
  never keep the text field from appearing).
- Tasks silently moved or lost: nothing changes day without a user decision
  (see review).

## Constraints

- Native: Swift + SwiftUI (AppKit where SwiftUI falls short, e.g. the floating
  panel). Xcode 27 is installed; target the current macOS.
- Code and code comments in English.
- Commits use gitmoji with the real unicode characters (`✨ Add capture panel`).
- No code signing identity exists on this Mac. TCC permissions (Accessibility,
  Automation) are bound to the code signature, so an ad-hoc signed build loses
  them on every rebuild. The plan must set up a stable signing identity first:
  Xcode "Personal Team" with the user's free Apple ID, or a self-signed
  certificate in the Keychain. (Builder's choice; the user will do the Apple ID
  login step themselves if needed.)

## Approaches considered

- **A. Plain JSON file (chosen).** One file,
  `~/Library/Application Support/Ardoise/ardoise.json`, loaded in memory at
  launch and rewritten atomically on every change. Human readable, greppable,
  and a script or agent could append tasks later (not in v1, see Data model). Whole-file load is fine for
  thousands of tasks; history archiving can come later if it ever matters.
- **B. SwiftData.** Apple's official SQLite layer. Opaque data, no native
  ordered relationships (manual sort index anyway), still surprising on macOS;
  its main benefit, CloudKit sync, is not wanted. Rejected.
- Electron/Tauri rejected (native wanted); Raycast extension rejected (external
  dependency, limited capture UI).

## Data model

A task has: id, title (free text), optional context, the day it belongs to,
its position in that day, a status, and timestamps (created, completed).

- Status: `open`, `done`, `dropped`, `later`.
- Day: a calendar date (no time). `later` tasks have no day.
- Context: kind (gmail, slack, intellij, herdr, browser, finder, app), a short
  label shown in the chip (mail subject, page title, file name, workspace
  label), and something to reopen it (a URL, or app bundle id plus a
  kind-specific payload such as the Herdr workspace id).

In v1 the app is the only writer of the file (my call): it is read at launch
only. External writers (scripts, agents) are a later feature that will need
file watching and merging; until then the format carries a `version` field so
it can evolve.

Writes are atomic (write to temp file, rename) so a crash never corrupts the
file. If the file is unreadable at launch, the app must not overwrite it: keep
it aside and tell the user.

## Capture

- Global shortcut, configurable, default ⌃⌥Space (my call: ⌥Space alone often
  collides with Raycast/Alfred/Spotlight setups).
- Opens a small floating panel over the current app, text field focused,
  detected context shown as a chip under it with an ✕ to remove and a way to
  edit or paste a link instead.
- Enter saves to the end of today's list and closes the panel; Esc cancels.
  The previously active app gets focus back.
- Context detection runs asynchronously with a short timeout; the field is
  usable immediately and the chip fills in when ready.

```
┌─────────────────────────────────────────────┐
│ ▸ Relancer Paul sur le ticket RS-123_       │
│   🔗 Gmail · « Re: livraison RS-123 »   ✕   │
└─────────────────────────────────────────────┘
```

### Context detection, per frontmost app

Decided in conversation:

- **Browser (Gmail web and any page)**: URL and title of the active tab via
  AppleScript. Installed browsers: Safari, Google Chrome, Firefox. Firefox has
  no AppleScript URL access; fall back to the generic app context there (my
  call). A `mail.google.com` URL gets the "Gmail" kind.
- **Slack desktop**: no scripting API. If the clipboard holds a Slack message
  link copied recently (about a minute, my call), use it; otherwise link to
  the conversation on screen, read from the page's address through the
  Accessibility API. The user can still paste a link. Reopening uses the URL
  (Slack handles its own links).
- **IntelliJ IDEA**: window title via the Accessibility API gives project and
  file; turn that into a link that reopens the file in IntelliJ (`idea://`
  scheme or equivalent; builder to verify what the installed IDEA accepts).
- **Herdr** (`dev.herdr.app`, terminal workspace manager for AI agents): it
  ships a CLI with a local socket API (`herdr api snapshot`,
  `herdr workspace focus`). Take the focused workspace (label, cwd, branch
  are in the API schema) and reopen with `herdr workspace focus <id>`. Builder
  verifies the exact snapshot shape with `herdr api schema --json`.
- **Finder**: the selected file, reopened as a file URL.
- **Any other app**: app name and front window title; clicking reopens the app.

Permissions: Automation (per scripted app, asked on first use) and
Accessibility (window titles). The app must keep working without them, just
with poorer context, and explain how to grant them.

## The day (main window)

```
┌ Ardoise ─────────────────── mardi 1 déc. ┐
│ Hier, à trier (2)                     ▸  │
│──────────────────────────────────────────│
│ ○ Relancer Paul sur RS-123   ✉ Gmail     │
│ ○ Répondre à Marie (deploy)  💬 Slack    │
│ ○ Follow-up: cache invalidation  ⌘ IDEA  │
│ ● Review PR #412             🌐 GitHub   │
│──────────────────────────────────────────│
│ Plus tard (5) · Historique               │
└──────────────────────────────────────────┘
```

- Simple ordered list of today's tasks. Reorder by drag and drop and with
  ⌥↑ / ⌥↓.
- Clicking the context chip reopens the source.
- Checking a task marks it done; it stays visible struck through until the day
  ends.
- Double-click edits title and context.
- Entry points to the Later list and to History.

## Evening review

- On working days at a configurable time (default 18:00, my call), a
  notification invites the review; it can also be started any time.
- Shows unfinished tasks one by one, keyboard driven: **D** tomorrow,
  **P** later, **A** drop (French initials, matching the UI language).
- Skipped review: the next day, unreviewed tasks from previous days sit in a
  "Yesterday, to sort" block at the top of the day, and the review is offered
  at first open or first capture. Nothing changes day silently.
- Later: a separate undated list; tasks are pulled back into today by hand.

### Days (decided with the user)

- The day switches at **04:00**, not midnight: a capture at 00:30 belongs to
  the previous day.
- Working days are Monday to Friday. **D** means "next working day": on a
  Friday evening it sends the task to Monday. No review notification on
  Saturday and Sunday.
- When the review is done in the morning on leftovers from a previous day,
  **D** means today and is labelled so.
- A task needs triage when it is `open` and its day is before today. No
  per-task or per-day "reviewed" flag (my call): tasks captured after the
  evening review simply show up in "Yesterday, to sort" the next day, and the
  review can be run as many times as wanted. Leftovers from several past days
  (holidays) are triaged together in the same block.
- The capture panel never shows or blocks on the review (my call, the
  5-second rule wins): the review is offered when the main window opens and
  through the evening notification.
- History: done and dropped tasks browsable day by day (useful for "what did I
  do yesterday" at a daily standup).

## App shell (my calls)

- Menu bar icon (open the day, capture, start review, settings, quit) plus a
  regular main window; launch at login option.
- Settings: capture shortcut, review time, launch at login, permission status.
- UI language: French (the user's language); code in English.

## Left to the builder

- Project layout (Xcode project vs generated), global hotkey implementation
  (Carbon API or a small well-known package), floating panel details,
  AppleScript execution strategy, test strategy for the pure parts (store,
  day rollover, context parsing).
- Exact deep-link formats for IntelliJ and Herdr, after checking the installed
  versions.
