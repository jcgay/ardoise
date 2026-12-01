# Herdr context: back to the agent, or resume its Claude session

## Intent

Most coding tasks are noted while working in a Herdr space, often next to a
Claude Code agent. Clicking the task's chip later (evening review, next
morning) must take the user back to that agent, or, when the agent is gone,
reopen its Claude conversation where it ran.

The current integration calls the `herdr` CLI (`herdr api snapshot`), whose
server is not the one the Herdr desktop app runs: it never detects anything.

## Goals

- Capture, when Herdr is frontmost: the shown space, the focused terminal, its
  folder, the Claude session running in it (if any) and the repository's main
  checkout.
- Open, in this order:
  1. the live terminal running that Claude session: focus it;
  2. the session is not running anywhere and its folder exists: a new tab
     `claude --resume <id>` in the space showing that folder, or a new space
     on the folder;
  3. no Claude session captured: the space if it is still open, else a new
     space on the folder;
  4. the folder is gone (`wt-prune` deletes merged worktrees every morning):
     an alert says the worktree was deleted and the session cannot be
     resumed, then a new space opens on the main checkout.
- Then Herdr is activated.

## Non-goals

- Remote machines (`machine` set on a space): treated as no context beyond
  the label.
- Resuming a session from another folder than the one it ran in.
- Migrating old `herdrWorkspaceID` data: it never held anything.

## How it works

Only the Herdr CLIs, found in `/opt/homebrew/bin`, `/usr/local/bin` or
`~/.local/bin` (apps started from Finder have a minimal PATH):

- `herdr-app status`: `space`, `focused_pane`, `agent` (terminal of the
  focused agent, may be null).
- `herdr-app ls`: `spaces[].{id, name, folder, machine, tabs[].terminals[].{terminal, pane, app}}`.
  The focused terminal is `status.agent`, else the terminal whose `pane` is
  `focused_pane`.
- `hc get <terminal>`: `state`, `title`, `foreground.{pid, cwd}`.
- `~/.claude/sessions/<pid>.json`: `sessionId` of the Claude process with
  that pid. This maps a terminal to its session exactly, even with several
  Claude sessions in one folder.
- `git -C <cwd> rev-parse --path-format=absolute --git-common-dir`: its
  parent is the main checkout (when it ends in `/.git`).
- `herdr-app do <command> '<json>'` with `agent.focus {terminal}`,
  `space.select {id}`, `space.new {folder, argv?}`,
  `tab.new {space, folder, name, argv}`. This is the same opening logic as
  the user's `pr` Herdr mod (`resume` in `mods/pr/main.js`).

To know whether a session still runs at opening: `hc get` on the captured
terminal, then on every live `claude-code` terminal from `hc ls`, comparing
`~/.claude/sessions/<foreground.pid>.json` with the captured id.

The chip label is the terminal title (Claude sets it to the conversation
topic), else the space name, followed by the folder's last component.

## Model

`TaskContext.herdrWorkspaceID` is replaced by `herdr: HerdrLocation?`:
`space`, `terminal`, `folder`, `checkout?`, `claudeSession?`. Old files still
decode: unknown keys are ignored.

The parsing of each CLI output and the choice of the opening action are pure
functions in `ArdoiseCore`, unit tested; the app side only runs processes.

## Approaches considered

- **CLI calls from Ardoise (chosen):** no change to the Herdr configuration,
  same pattern as the existing integration.
- **A Herdr mod receiving open requests** (like `pr-open`): one more moving
  part in the user's Herdr config for what the CLI already does.
- **A `herdr://` URL scheme:** does not exist.

## Left to the builder

Process timeouts (detection is already capped at 1.5 s by `firstResult`),
the exact alert wording, the name of the resumed tab (`↺ <label>`).
