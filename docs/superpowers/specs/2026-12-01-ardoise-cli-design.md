# Ardoise CLI

## Intent

Let other tools, Herdr first, list today's tasks and mark them done without
knowing how `ardoise.json` is laid out. Ardoise stays the only code that reads
and writes its storage format; others call the `ardoise` command. The Herdr
side (keybinding, popup, pane filter) is built in a separate session.

## Goals

- `ardoise list`: today's list (open and done, in order), human-readable.
- `ardoise list --json`: the same list for programs.
- `ardoise done <id>`: mark a task done, whether the app is running or not.

## Non-goals

Capture, rename, reorder, triage, Plus tard, Historique from the CLI. The
Herdr integration itself.

## Anti-goals

- The CLI writing `ardoise.json`, or the app's next save silently erasing a
  CLI change.
- The CLI moving or touching an unreadable file (`Store.load()` moves it
  aside: the CLI must not go through `Store(fileURL:)`).
- `ardoise done` run twice reopening the task (`toggleDone` toggles).

## Approaches

- **A. The CLI writes the file, the app watches and reloads it.** Works with
  the app closed, but makes two writers: an app change between the CLI write
  and the reload loses the CLI change. Rejected.
- **B. The CLI reads the file, asks the app to make changes through an
  `ardoise://` URL.** The app stays the only writer; the change goes through
  its Store, UI and undo. **Chosen.**
- **C. Everything through the app (XPC or socket), reads included.** Much more
  code for two commands, needs the app running to list. Rejected.

## Design

**Core (`ArdoiseCore`).**
- A read-only loader that decodes `ardoise.json` with the same `FileFormat`
  and date strategy as `Store`, and never moves, creates or writes anything.
  It computes today's list with the same rules as `Store.dayList()` (shared
  code, not a copy).
- `Store.markDone(_ id:)`: sets `.done` and `completedAt` if open, does
  nothing if already done.
- Id prefix resolution: the 8 first hex characters of the UUID are shown;
  `done` accepts any unique prefix, case-insensitive.

**CLI target.** New executable target depending on `ArdoiseCore` only. The
target and the binary cannot be named `ardoise`: it would collide with
`Ardoise` on a case-insensitive file system (build dir, `Contents/MacOS`).
Target `ArdoiseCLI`, copied by `scripts/bundle.sh` to
`Ardoise.app/Contents/Helpers/ardoise`; `scripts/install.sh` symlinks it as
`ardoise` in a directory on the PATH.

- `list`: one line per task, `<8-char id>  [x] <title>` (or `[ ]`), plus the
  context label when there is one.
- `list --json`: a JSON array of the tasks, each with `id` (full UUID),
  `title`, `status`, `day`, `position` and `context`.
- `done <id>`: resolves the id from the file, opens
  `ardoise://done?id=<full uuid>` in the background (`NSWorkspace`, without
  activating the app; macOS launches it if needed), then re-reads the file
  for up to 10 seconds until the task is done. Exit 0 if so, exit 1 with a
  message otherwise.
- Errors (missing or unreadable file, unknown or ambiguous id, timeout): a
  message on stderr, non-zero exit, file untouched. No file means an empty list.

**App.**
- `Support/Info.plist` declares the `ardoise` URL scheme.
- The `AppDelegate` handles `application(_:open:)` (no window opened) and
  routes `done?id=` to `Store.markDone`. Unknown hosts or ids are ignored.
  No ⌘Z for it: the app's undo managers belong to its windows, and a change
  from the terminal has none.

## Calls made by Claude (to check)

- `--json` encodes the fields above directly from `Todo`. shortcut: the
  public output then follows the storage field names; add a dedicated output
  type the day the storage format changes.
- "Today's list" means what the Journée window shows; leftovers from past
  days are not listed.
- Symlink location for the CLI (`/opt/homebrew/bin` or `~/.local/bin`) is
  left to the builder, whichever is on the PATH.
