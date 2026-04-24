# Rep-Completion "Bump Tempo" Not Persisted

**Type:** Bug (confirmed, root cause located)
**Reporter:** developer (dog-food, 2026-04-24)
**Priority:** high — silently breaks the primary advancement signal in drill mode
**Status:** ready for engineering

## Problem

When a drill set finishes cleanly enough to trigger a tempo-bump recommendation, the user sees a prompt ("Bump to X BPM next time") and taps it. The UI dismisses and appears to confirm. In practice, **the segment's `currentTempo` is never updated** — the next drill on this segment starts at the old tempo, the dashboard shows the old tempo, persistence holds the old tempo.

## Observed behavior

1. Finish a rep-mode drill with a high enough clean-rate to surface the `Bump` option on the rep-completion prompt.
2. Tap **Bump to X BPM next time**.
3. Prompt dismisses; `Attempt` is saved correctly (visible in session history, clean-rate stats, etc).
4. Reopen the piece. Segment still shows the **old** tempo. Starting a new drill uses the old tempo.

## Expected behavior

Tapping `Bump` **persists the recommended new tempo on the segment**. The segment's `currentTempo` becomes the bumped value. The next drill on this segment launches at the new tempo. The dashboard reflects the new tempo.

Tapping `Keep` (the hold option) or `Drop` (the back-off option) has the analogous persistence behavior for their respective tempo deltas.

## Root cause

- `Piano-Practice-Accompany/Views/DrillScreen.swift:645–680` — `RepCompletionPrompt` offers the `Bump` / `Keep` / `Drop` choices and fires `onChoice(choice)` on tap.
- `Piano-Practice-Accompany/Views/DrillScreen.swift:565–577` — `save(with choice: RepChoice)` receives the choice but explicitly discards it:

  ```swift
  func save(with choice: RepChoice) {
      // ... build Attempt ...
      _ = choice   // <-- the bug: choice is dropped
      // save attempt
      onFinished(attempt)
  }
  ```

- No call to `state.updateSegment(...)` exists on this code path. The Segment on screen is a copy of `state.segment(for: segmentId)`; mutating its `currentTempo` locally (as happens in drill UI bindings) without round-tripping through `state.updateSegment(...)` never reaches persistence.
- Matches the known hazard in `CLAUDE.md` → *Bug patterns* → "Segment-scoped work using `state.segment(for: id)` after mutation."

## Fix outline (non-binding)

1. `save(with choice: RepChoice)` must resolve the new tempo from the recommendation engine using the same logic that produced the prompt's shown value — do not re-compute it divergently from the prompt's display. Extract a shared helper if needed.
2. Apply the new tempo to a fresh copy of the segment pulled from `state.segment(for: segmentId)`, then call `state.updateSegment(updatedCopy)`.
3. `.keep` → no tempo change, no mutation needed.
4. `.drop` → same as `.bump` but with the engine's drop-tempo value.
5. Ensure the call happens **before** `onFinished(attempt)` so any listener reading the segment reflects the new tempo.

## Acceptance criteria

1. Finishing a drill and tapping `Bump to X BPM next time` changes the segment's `currentTempo` to X. Closing the drill flow returns to a dashboard that shows X.
2. Closing and relaunching the app shows X (persistence verified across cold start).
3. `Keep` leaves the tempo unchanged.
4. `Drop` updates the tempo to the engine-recommended lower value and persists it the same way as `Bump`.
5. The Attempt record (clean-rate, timestamps, result) is saved with the same data as before — no regression in session history.
6. If the user exits the prompt without choosing (via swipe-to-dismiss or other escape), no tempo change is made.

## Non-goals

- Changes to the tempo-recommendation thresholds (80 %/60 %).
- UI redesign of the rep-completion prompt.
- Cross-segment tempo propagation.
- Undo of a just-applied bump.

## Open questions

None. The fix is mechanical.
