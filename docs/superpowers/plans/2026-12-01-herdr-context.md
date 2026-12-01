# Herdr Context Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Herdr chip takes the user back to the captured Claude agent, or resumes its session in its folder.

**Architecture:** Pure parsing of the `herdr-app` / `hc` / Claude session outputs and the choice of the opening action live in `ArdoiseCore` (tested). The app runs the processes and the `herdr-app do` commands.

**Tech Stack:** Swift 6, SwiftPM, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-01-herdr-context-design.md`

## Global Constraints

- Code and comments in English, UI text in French.
- Gitmoji commits, on `main` (the user asked to stay on main), not pushed.
- CLIs looked up in `/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin`.
- Old stored JSON (with `herdrWorkspaceID`) must still decode.

## Review Focus

- Focused pane is a plain shell (`status.agent` null): terminal found by `focused_pane`, no session.
- Captured terminal now runs a different Claude session (after `/clear` or reuse): not focused, search continues.
- Space on a remote machine: no location captured.
- Folder deleted and no checkout known: alert, nothing opened besides activating Herdr.
- `herdr-app` absent or failing at capture: generic app context (existing fallback).

---

### Task 1: Herdr location model and parsers

**Files:**
- Modify: `Sources/ArdoiseCore/TaskContext.swift`
- Create: `Sources/ArdoiseCore/Herdr.swift`
- Modify: `Sources/ArdoiseCore/ContextParsing.swift` (remove `herdr(snapshotJSON:)`)
- Test: `Tests/ArdoiseCoreTests/HerdrTests.swift` (move/replace the 3 herdr tests of `ContextParsingTests.swift`)

**Interfaces:**
- Produces:
  - `public struct HerdrLocation: Codable, Equatable, Sendable { space: String; terminal: String; folder: String; checkout: String?; claudeSession: String? }`
  - `TaskContext.herdr: HerdrLocation?` replacing `herdrWorkspaceID`.
  - `enum HerdrParsing`:
    - `focus(status: Data, ls: Data) -> (space: String, spaceName: String?, spaceFolder: String?, terminal: String)?`; nil when the space has a `machine` or no terminal is found.
    - `terminal(get: Data) -> (live: Bool, pid: Int32?, cwd: String?, title: String?)?`
    - `claudeSession(sessionFile: Data) -> String?` (`sessionId`)
    - `checkout(gitCommonDir: String) -> String?` (parent when the trimmed path ends in `/.git`)
    - `liveClaudeTerminals(hcLs: Data) -> [String]` (`state == "live"`, `agent == "claude-code"`)
    - `spaceShowing(folder: String, ls: Data) -> String?` (local space whose `folder` equals it)
    - `label(title: String?, spaceName: String?, folder: String) -> String`: `"<title or spaceName> · <last component>"`, just the component when both empty.

- [ ] Write tests with the real shapes seen on this machine (status `{"space":"s1","focused_pane":"p2","agent":null}`, ls with terminals `{terminal,pane,app}`, `hc get` with `foreground.pid/cwd`, `title`, `state`), including: agent null resolved through `focused_pane`, remote space → nil, decoding an old context JSON with `herdrWorkspaceID`.
- [ ] Run `swift test --filter HerdrTests`, expect compile failure.
- [ ] Implement, run `swift test`, all green.
- [ ] Commit `✨ Parse the Herdr app's focused terminal and Claude session`.

### Task 2: Opening decision

**Files:**
- Modify: `Sources/ArdoiseCore/Herdr.swift`
- Test: `Tests/ArdoiseCoreTests/HerdrTests.swift`

**Interfaces:**
- Produces:
  - `public enum HerdrAction: Equatable { case focus(terminal: String); case resume(space: String?, folder: String, session: String); case select(space: String); case newSpace(folder: String); case folderGone(checkout: String?) }`
  - `HerdrParsing.action(for: HerdrLocation, runningIn: String?, spaceExists: Bool, spaceShowingFolder: String?, folderExists: Bool) -> HerdrAction`
    - `runningIn`: the live terminal running `claudeSession`, if any → `.focus`.
    - else folder missing → `.folderGone(checkout)`.
    - else session → `.resume(space: spaceShowingFolder, …)`.
    - else space exists → `.select`, else `.newSpace(folder)`.

- [ ] Tests for each branch, then RED, implement, GREEN, full suite.
- [ ] Commit `✨ Choose how to reopen a Herdr context`.

### Task 3: App wiring

**Files:**
- Modify: `Sources/Ardoise/Context/ContextDetector.swift` (`dev.herdr.app` case; `Herdr` enum becomes a CLI runner by name)
- Modify: `Sources/Ardoise/Context/ContextOpener.swift`

**Interfaces:**
- Consumes Task 1 and 2.
- `CLI.run(_ name: String, _ arguments: [String]) async -> Data?` (generalizes `Herdr.run`, same lookup paths, same read-while-running).
- Capture: status + ls → `hc get` → `~/.claude/sessions/<pid>.json` → git common dir of `foreground.cwd` → `TaskContext(kind: .herdr, label:, bundleID: "dev.herdr.app", herdr:)`. Folder = `foreground.cwd`, else space folder.
- Open: find the running terminal (captured one first, then `liveClaudeTerminals`), check space in ls, folder on disk, then run the action with `herdr-app do <cmd> '<json>'`:
  - `.focus` → `agent.focus {terminal}`
  - `.resume` → `tab.new {space, folder, name: "↺ <label>", argv: ["claude","--resume",id]}` or `space.new {folder, tab, argv}`
  - `.select` → `space.select {id}`; `.newSpace` → `space.new {folder}`
  - `.folderGone` → NSAlert « Worktree supprimé » then `space.new {folder: checkout}` when known.
  Then activate `dev.herdr.app`.

- [ ] Implement, `swift build` with no warning, `swift test` green, `scripts/bundle.sh` succeeds.
- [ ] Read-only check on this machine: run the capture pipeline's CLI calls by hand and compare with what the parsers expect.
- [ ] Commit `✨ Reopen the captured Claude agent from a Herdr chip`.
