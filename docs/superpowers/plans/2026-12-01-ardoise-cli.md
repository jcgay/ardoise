# Ardoise CLI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An `ardoise` command that lists today's tasks (text or JSON) and marks one done through the running app.

**Architecture:** `ArdoiseCore` gains a read-only loader, the shared day-list rule, `markDone`, short-id lookup and the `ardoise://done` URL format. A new `ArdoiseCLI` executable reads the file through them and opens the URL; the app handles it in its `AppDelegate`, staying the only writer.

**Tech Stack:** Swift 6.2, SwiftPM, swift-testing, AppKit (`NSWorkspace`).

**Spec:** `docs/superpowers/specs/2026-12-01-ardoise-cli-design.md`

## Global Constraints

- macOS 26, Swift tools 6.2, no new dependency.
- The CLI never writes, creates or moves `ardoise.json`; it never calls `Store(fileURL:)`.
- Target `ArdoiseCLI`; installed binary `Ardoise.app/Contents/Helpers/ardoise`, symlinked as `ardoise` on the PATH.
- URL: `ardoise://done?id=<full uuid>`.
- Short id: first 8 characters of the UUID, lowercased.
- `done` waits at most 2 seconds for the file to show the task done.
- Commit subjects start with a gitmoji, like the repo history; footer `Closes #17`.

## Review Focus

- `done` on a task already done: exit 0, task stays done (not reopened).
- Id prefix matching two tasks: error naming the ambiguity, nothing changed.
- Id typed in upper case or as a full UUID: accepted.
- `ardoise.json` missing: `list` prints nothing and exits 0; `done` says the task is unknown.
- `ardoise.json` unreadable: error on stderr, exit 1, file untouched (no `.corrupt-` file appears).

---

### Task 1: Core support

**Files:**
- Modify: `Sources/ArdoiseCore/Store.swift`
- Create: `Sources/ArdoiseCore/CommandLine.swift` (short id, lookup, URL)
- Test: `Tests/ArdoiseCoreTests/StoreTests.swift`, `Tests/ArdoiseCoreTests/CommandLineTests.swift`

**Interfaces:**
- Produces:
  - `Store.readTodos(at url: URL) throws -> [Todo]` (`nonisolated static`): `[]` when the file is missing, throws when it cannot be decoded. `load()` uses it.
  - `Store.dayList(_ todos: [Todo], on day: Day) -> [Todo]` (`nonisolated static`): open and done tasks of `day`, by position. `list(of:)` uses it.
  - `Store.markDone(_ id: UUID)`: open → done with `completedAt = now()`; already done → no change, no save.
  - `Todo.shortID: String`
  - `enum TodoLookup: Equatable { case found(Todo), notFound, ambiguous([Todo]) }` and `func findTodo(_ prefix: String, in todos: [Todo]) -> TodoLookup` (case-insensitive prefix of `id.uuidString`).
  - `enum ArdoiseURL { static func done(_ id: UUID) -> URL; static func doneID(from url: URL) -> UUID? }`

- [ ] **Step 1: Write the failing tests**

In `StoreTests`: `markDoneIsIdempotent` (add a task, `markDone` twice: status `.done`, `completedAt` equals the first call's time even after moving the clock), `readTodosSeesSavedTasks` (add two tasks, `Store.readTodos(at: fileURL)` returns them), `readTodosOfMissingFileIsEmpty`, `readTodosOfUnreadableFileThrowsAndLeavesIt` (write `"nope"`, expect a throw, file content still `"nope"`, no other file in `directory`).

In `CommandLineTests`: `shortIDIsEightLowercaseChars`, `findTodoByPrefixIgnoresCase`, `findTodoByFullUUID`, `findTodoAmbiguous` (two todos with ids `AAAAAAAA-...-1` and `AAAAAAAA-...-2`, prefix `aaaa` → `.ambiguous` with both), `findTodoNotFound`, `doneURLRoundTrips` (`ArdoiseURL.doneID(from: ArdoiseURL.done(id)) == id`, and the URL string is `ardoise://done?id=<uuid>`), `doneIDRejectsOtherURLs` (`ardoise://other?id=<uuid>`, `ardoise://done?id=garbage`, `https://done?id=<uuid>` → nil).

- [ ] **Step 2: Run `swift test` — expect compile failures on the missing symbols**

- [ ] **Step 3: Implement the interfaces above**

- [ ] **Step 4: Run `swift test` — all pass**

- [ ] **Step 5: Commit** `✨ Read tasks and mark one done for the command line`

### Task 2: The `ardoise` command

**Files:**
- Modify: `Package.swift` (executable target `ArdoiseCLI`, depends on `ArdoiseCore`)
- Create: `Sources/ArdoiseCLI/main.swift`

**Interfaces:**
- Consumes: everything Task 1 produces, `Store.defaultFileURL`, `Day.current(now:)`.

- [ ] **Step 1: Implement `main.swift`**

- `list`: `Store.dayList(readTodos, on: Day.current(now: Date()))`, one line each: `<shortID>  [x] <title>` (`[ ]` when open), then `  · <context.label>` when there is a context.
- `list --json`: `JSONEncoder` with `.iso8601` dates and `[.prettyPrinted, .sortedKeys]`, encoding the `[Todo]` array. Comment: `// shortcut: the output follows Todo's storage fields; add an output type the day the storage format changes.`
- `done <id>`: `findTodo` against all todos; `.notFound` / `.ambiguous` → stderr message (ambiguous lists the matching short ids and titles), exit 1. Found and already done → exit 0. Otherwise open `ArdoiseURL.done(id)` with `NSWorkspace.shared.open(_:configuration:)`, `activates = false`; re-read the file every 100 ms up to 2 s; exit 0 when the task is done, else stderr `Ardoise n'a pas confirmé…` and exit 1.
- Any other arguments: usage on stderr, exit 2. Read errors: message on stderr, exit 1.

- [ ] **Step 2: Verify** `swift build` succeeds, then `swift run ArdoiseCLI list`, `list --json` and `done zzzz` (expect "unknown", exit 1) against the real file (read-only).

- [ ] **Step 3: Commit** `✨ Add an ardoise command to list today's tasks`

### Task 3: The app answers `ardoise://done`

**Files:**
- Modify: `Support/Info.plist` (`CFBundleURLTypes`, scheme `ardoise`)
- Modify: `Sources/Ardoise/ArdoiseApp.swift` (`AppDelegate.application(_:open:)`)
- Modify: `scripts/bundle.sh` (copy the CLI to `Contents/Helpers/ardoise`), `scripts/install.sh` (symlink `ardoise` into `/opt/homebrew/bin`), `README.md` (CLI section)

- [ ] **Step 1: Implement** the delegate method: for each URL with `ArdoiseURL.doneID`, `AppState.store.markDone(id)`; ignore others. It must not open a window.

- [ ] **Step 2: Verify end to end** `scripts/install.sh`, capture a throwaway task, `ardoise list` shows it, `ardoise done <short id>` exits 0, the Journée window shows it done; run it again (exit 0, still done); quit the app and run `done` on another task (app launches, exit 0).

- [ ] **Step 3: Commit** `✨ Mark a task done from the ardoise command`
