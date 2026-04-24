# Drill Tempo Controls Silently Disabled Mid-Set

**Type:** Bug (UX — reads as "buttons broken")
**Reporter:** developer (dog-food, 2026-04-24)
**Priority:** medium — not data-corrupting, but confusing enough that the user reports the app "can't click +/−"
**Status:** ready for engineering

## Problem

In drill mode, after the first rep is logged (rep-mode) or the timer starts (time-mode), the tempo **+** and **−** buttons become greyed out with no explanation. The user sees unresponsive buttons and interprets the app as buggy. The underlying behavior is intentional (don't mix tempos mid-set), but the dead UI violates the contract that greyed affordances should explain themselves.

A separate complaint in the same session — "can't tune down volume" — is likely a different issue: the metronome volume slider lives inside `SessionControlsPanel`, which is opened via the session indicator in the piece-detail toolbar. If the user didn't open the controls panel, they never saw the slider. Documenting here so the engineer can verify discoverability of the panel before assuming the slider itself is broken.

## User stories

- **US-1:** *As a drilling pianist, when I realize mid-set that my chosen tempo was wrong, I want to reset the set and try a different tempo — in one tap, without quitting the drill.*
- **US-2:** *As a drilling pianist, when a control is disabled, I want a visible reason — not silence.*

## Observed behavior

1. Open a segment in drill mode. Tempo shows, **+**/**−** buttons active.
2. Play the first rep and log it (rep-mode) or start the timer (time-mode).
3. Attempt to tap **+** or **−**. Buttons are greyed out. No hint, no affordance to unlock.

## Expected behavior

- Tempo **+**/**−** buttons remain visually disabled (current behavior is correct as a data integrity guard), **but** carry a small caption or "tap to reset" overlay that explains the lock and offers a one-tap escape.
- Tapping the disabled control (or a dedicated reset pill adjacent to it) clears `repResults` / stops the timer, confirms with a subtle haptic or visual tick, and re-enables the tempo controls.
- The user-initiated reset does **not** save a partial `Attempt`.

## Grounding

- `Piano-Practice-Accompany/Views/DrillScreen.swift:407–415` — tempo **+**/**−** buttons apply `.disabled(hasStarted)`.
- `Piano-Practice-Accompany/Views/DrillScreen.swift:82–84` — `hasStarted` is `!repResults.isEmpty || timerActive || timeModeCompleted`.
- No "reset set" affordance exists today.
- `Piano-Practice-Accompany/Views/SessionControlsPanel.swift:89–111` — metronome volume slider lives here. Reachable by tapping the session indicator while a session is active. Works correctly per Phase 1 investigation; no known bug.

## Fix outline (non-binding)

- Replace the silent `.disabled(hasStarted)` pattern with a wrapping control that:
  - Renders the buttons greyed when `hasStarted`.
  - Shows a tiny "Locked · reset" caption beneath or beside the +/− row.
  - On tap (of either button or the caption), shows a confirmation ("Reset set and change tempo?") → yes → clear `repResults`, stop `timerActive`, re-enable. No attempt saved.
- Keep the data-integrity guarantee: tempo changes are not silently applied over a partial set.

## Acceptance criteria

1. After the first rep is logged or the timer starts, the tempo +/− buttons are visually disabled **and** carry a visible "Locked — tap to reset set" hint.
2. Tapping the disabled area surfaces a confirmation. Confirming clears all pending reps and the running timer, and re-enables the tempo controls.
3. No `Attempt` is saved when the user resets.
4. Cancelling the confirmation returns to the drill in its current state with no data changes.
5. The metronome volume slider in `SessionControlsPanel` is manually verified working — if the user still reports "can't tune volume" after this fix lands, open a separate bug.

## Non-goals

- Allowing tempo change mid-set **without** resetting (this would conflate rep-level stats across tempos and break clean-rate math).
- Undo of a reset.
- Keyboard shortcuts.

## Open questions

None.
