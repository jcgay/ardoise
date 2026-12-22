# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

Recorded as `ios` so design work follows Apple's platform guidance. Ardoise is a native **macOS** app (SwiftUI and AppKit, macOS 26 minimum), not an iPhone app: menu bar, windows, a floating capture panel, pointer and keyboard first. Apple's guidance applies in its macOS form: the macOS HIG, pointer-sized controls, sidebars, toolbars and menus; the iPhone-only rules (tab bars, 44 pt touch targets, safe areas, edge-swipe back) do not.

## Users

Its author first: a developer working all day across Gmail in the browser, Slack, IntelliJ and Herdr (a desktop app running Claude Code agents in spaces and worktrees). Tasks mostly come from that work: a Slack message to act on, a follow-up thought while coding, a mail to answer. The repository is public, so other macOS developers may install it later; the design should stay legible to them without being built for them (no onboarding funnel, no account).

## Product Purpose

Capture the day's tasks in a few seconds without leaving what you are doing, and find your way back to where each one came from. Success: noting a task costs less than forgetting it, and the evening review carries what is left to the next working day without friction.

## Positioning

The task keeps its context: the Gmail thread, the Slack message, the IntelliJ file, the Herdr space or Claude session it was noted in. One click on its chip goes back there, down to resuming the Claude conversation that was running when the task was noted.

## Operating Context

- Capture: a global shortcut (default ⌃⌥Space) opens a floating panel over the current app, which stays frontmost. The context is guessed from that app and can be edited or replaced by a pasted link.
- The day: an ordered list of today's tasks, reorderable, checkable, editable.
- Evening review (or the next morning if skipped): each leftover goes to the next working day, to "Plus tard", or is dropped. Days roll over at 4:00; working days are Monday to Friday. A weekday notification offers the review.
- Also: "Plus tard" list, history, settings (shortcut, launch at login, Accessibility and Automation status).
- Lives in the menu bar plus regular windows.

## Capabilities and Constraints

- Single Mac, local only: data in `~/Library/Application Support/Ardoise/ardoise.json`. No sync, no account, no mobile companion (the author's phone is Android).
- Context detection relies on AppleScript (Safari, Chrome, Finder), Accessibility (IntelliJ, window titles, the Slack conversation), the clipboard (Slack message links copied in the last minute) and the `herdr-app` / `hc` CLIs.
- UI text in French; code and comments in English.
- Installed locally via `scripts/install.sh`, signed with a self-signed identity.

## Brand Commitments

- Name: Ardoise.
- The app icon (wooden frame, dark slate, chalk check marks, `Support/Icon/AppIcon.svg`) is kept. The interface does not have to follow the slate/chalk metaphor.
- The menu bar icon is a pixel-aligned template image, sharp on 1x external displays.

## Evidence on Hand

- The running app and its source; screens: capture panel, day window, review, "Plus tard", history, settings.
- No users other than the author, no testimonials, no metrics. Nothing to fabricate.

## Product Principles

1. Capture beats organization: anything that slows the capture panel down loses.
2. Context is the product: a task without a way back is just a line of text.
3. Stay out of the way: never steal focus from the app the user is working in.
4. The day is short-lived: today's list, then a deliberate review, not an ever-growing backlog.
5. Native first: behave like a well-made Mac app, so the author and any later user already know how it works.
