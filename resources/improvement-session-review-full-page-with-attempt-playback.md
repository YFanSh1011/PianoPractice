# Session Review — Full-Page Presentation + Per-Attempt Playback and Detail

**Type:** Improvement (presentation change + bookmark interaction expansion)
**Reporter:** developer (dog-food, 2026-04-24)
**Priority:** medium — session review is functional but feels "cramped" as a sheet and under-delivers on per-attempt inspection
**Status:** ready for engineering

## Problem

Session review today is presented as a modal `.sheet`, which feels windowed — it doesn't match the reflective weight of the surface. Attempt bookmarks on the timeline are clickable but only **seek** the scrubber; they do not **play** the attempt's specific audio slice, and they do not surface the attempt's metadata (tempo, outcome, rep results). The user wants to click an attempt and *hear that attempt* — the exact recorded slice of them playing that drill — with context about what happened.

## User stories

- **US-1:** *As a pianist reviewing a session, I want the review screen to feel like a full page, not a popover — I'm here to reflect.*
- **US-2:** *As a pianist who spotted a rough bookmark mid-session, I want to click it and hear just that attempt, so I can diagnose what went wrong.*
- **US-3:** *As a pianist, when I select an attempt, I want to see its tempo, outcome, and per-rep detail so I can correlate what I heard with what I logged.*

## Presentation change

Replace `.sheet(item:)` with `.fullScreenCover(item:)` at the three call sites that open `SessionReviewView`:

- `Piano-Practice-Accompany/Views/DashboardPanelView.swift:54–59`
- `Piano-Practice-Accompany/Views/SessionSummaryView.swift:66–68`
- `Piano-Practice-Accompany/Views/SettingsView.swift:147`

`SessionReviewView` already renders inside its own `NavigationStack` with a "Done" toolbar item — no additional changes needed for the cover to dismiss correctly.

## Per-attempt playback

Today, tapping an attempt bookmark calls `seekToAttempt(...)` which repositions the scrubber. Extend it to:

1. **Play a bounded audio slice** from `attempt.startedAt` offset for `attempt.durationSeconds` seconds, then stop automatically at the slice end.
2. **Respect existing play-state rules** per the session-audio spec: if audio was playing, keep playing the new slice. If paused, seek to the slice start and stay paused until the user presses play. (This matches the current behavior for module-band taps.)
3. **Out-of-range attempts** — if the attempt occurred after the recording ended (`endReason == .appBackgrounded` etc.), no-op with a toast "No audio for this attempt."
4. **The scrubber still reflects live position during slice playback** so the user can see where in the slice they are.
5. **"Continue past module boundary" toggle does not apply to attempt slices.** Attempt-slice playback is always bounded; continuing past the attempt's end would be a nonsensical escalation.

## Attempt detail card

When an attempt is selected (whether the user just tapped its bookmark for playback or used another selection method — see open question below), a card appears adjacent to the timeline (below on narrow, beside on wide layouts) showing:

- **Tempo** at which the attempt was played.
- **Outcome** — clean / rough / mixed / solid, colored with the existing token (`ppClean` / `ppRough` / etc.).
- **Module kind** — the module this attempt belonged to (guided / free / run-through).
- **Wall-clock time** — e.g., "11:42 AM" within the session.
- **Rep results** — for rep-mode attempts, a row of tiny colored dots showing each rep's outcome. For time-mode, duration only.
- **Section** — segment name (position-based).

No editing, no notes, no charts. Plain card. Uses existing `Card` and `Pill` tokens.

## Clustering & selection

Bookmarks cluster when adjacent in time (existing behavior in `SessionReviewView.swift:460`). With the new detail card, clarify:

- Tapping a **single** bookmark selects that attempt (highlights it, shows its detail card, plays its slice per the play-state rules).
- Tapping a **cluster** plays the first attempt in the cluster and shows its detail card. Add a small chevron to step through the cluster (next/prev attempt).

## Grounding

- `Piano-Practice-Accompany/Views/SessionReviewView.swift:370–489` — `bookmarksOverlay`, `seekToAttempt`, cluster logic already built.
- `Piano-Practice-Accompany/Models/Attempt.swift` — `startedAt: Date`, `durationSeconds: Int?`, `overallResult: AttemptResult?`, `repResults: [AttemptResult]?` all present.
- `Piano-Practice-Accompany/Services/AudioPlaybackService.swift` — has `play(from: until:)` already; bounded playback is already a capability.
- `Piano-Practice-Accompany/Views/SessionReviewView.swift:513–532` — `outcomeCategory` per-attempt math for coloring dots; reuse for the detail card's outcome pill.

## Acceptance criteria

1. Opening session review from any of the three entry points presents a full-screen cover, not a sheet.
2. Tapping an attempt bookmark plays the audio slice from that attempt's `startedAt` to `startedAt + durationSeconds` and stops at the slice end.
3. When the tapped bookmark has no audio (recording didn't cover that moment), the app shows a toast and does not seek the scrubber.
4. While the slice plays, the selected attempt's detail card is visible beside/below the timeline with tempo, outcome, module kind, wall-clock time, and (for rep-mode) per-rep dots.
5. Clusters are navigable: tapping a cluster selects its first attempt; next/prev chevrons on the detail card step through the cluster.
6. The "Continue past module boundary" toggle does not extend attempt-slice playback past the attempt's end.
7. `SessionSummaryView` still shows its own session summary inline (the review stays as the deep-dive surface); no regression.
8. No regression in module-band tap behavior (still plays the module slice as before).

## Non-goals

- Waveform rendering.
- Editing, trimming, or annotating attempts.
- Exporting attempt clips.
- Rep-level bookmarks (attempt-level only; rep-level is too dense).
- Double-tap / long-press to jump into the segment's detail page (future work — flag but do not implement in v1).
- Changing the module-band behavior.
- Changing the "deleted recording" read-only mode.

## Open questions

- **Detail-card persistence across taps.** When the user taps a different bookmark, the detail card swaps instantly. When no bookmark is selected (e.g., just opened the review), what does the card area show? Recommendation: the existing inline session summary block lives in the same area, and the attempt detail card replaces it when an attempt is selected. A "back to summary" affordance on the card returns to the summary view. Flip if preferred.
- **Selection without playback.** Should there be a way to *view* an attempt's detail without *playing* the slice (for users who want to browse quietly)? Recommendation: no — a single tap is selection + play; if audio is paused (transport paused), tap seeks and shows the card but doesn't auto-start playback (per the play-state rule). That already satisfies the browse-quietly case.
