# Session Review — Promote to Dashboard + Attempt Bookmarks + Draggable Playback

**Type:** Improvement + bug fix (bundled because the scope overlaps one file)
**Reporter:** developer (self, post-dog-food)
**Priority:** medium — session review already exists but currently functions as "listen to audio" rather than "review what happened"
**Status:** ready for engineering

## Problem

The session review is a good skeleton — module-banded timeline + audio transport — but it's a listening surface, not a reviewing one:

1. **It doesn't show what happened inside the modules.** Attempts (with their clean/rough outcomes) are not visualized on the timeline. The user has to remember what they did or consult separate UI.

2. **Playback is broken in an obvious way.** There's no draggable scrubber — the playhead is a read-only bar — and the player sometimes resets to zero when the user expects it to resume. This makes it impossible to focus in on a specific moment of the recording.

The result: session review is used as a curiosity ("what did that sound like?") rather than a practice tool ("which attempt of System 2 sounded rough? — let me hear it again and the two before it"). Upgrading it into a real **session dashboard** is a high-leverage change because it doesn't require new data — attempts, timestamps, and outcomes all exist already.

## Expected behavior

The session review screen becomes the session's dashboard. Specifically:

### 1. Attempt bookmarks on the timeline

The module-banded timeline strip gains a second row of markers: one dot per attempt, positioned at the attempt's offset within the recording, colored by outcome:

| Outcome | Color token | Meaning |
|---|---|---|
| `.clean` / `.solid` | `ppClean` (green) | solid attempt |
| `.rough` / `.roughOverall` | `ppRough` (red) | rough attempt |
| `.mixed` | `ppMixed` (amber) | mixed |
| `nil` (skipped / unrecorded) | `ppTert` (muted grey) | no outcome |

Dots are small (6–8 pt), sit just below or on top of the module band, and don't crowd the view. If attempts overlap visually at a given zoom, cluster them into a single dot with a count badge — don't overlap them.

Tap behavior:
- Tap a bookmark → seeks playback to the attempt's `startedAt` offset and plays (or seeks-and-stays-paused if nothing was playing).
- Long-press a bookmark → shows attempt detail (segment name, tempo, result, timestamp) in a small popover. **Defer this if it's scope creep; tap-to-seek is the must-have.**

### 2. Draggable playback scrubber

Replace the read-only playhead with a draggable scrubber that spans the full timeline strip.

- Drag → seeks audio to the dragged-to offset.
- While dragging, the module band and any current-slice highlighting updates live so the user knows where they are.
- Release → if audio was playing before the drag, keep playing from the new offset. If paused, stay paused at the new offset.
- Tapping a module band (current behavior) still works: it jumps-and-plays that slice.
- Tapping an attempt bookmark (new behavior) works as above.

### 3. Session summary inline on the dashboard

The session-review screen already shows date, duration, module breakdown. Add inline:
- Total attempts, count by outcome (clean / rough / mixed).
- Segments practiced (count).
- Per-module attempt count.

All already derivable from `state.attemptsInSession()`. No schema change.

### Entry points — unchanged

Current access (session summary button + past-sessions list on piece dashboard) stays. No new tab, no new top-level surface.

## Grounding — file:line pointers

- `Piano-Practice-Accompany/Views/SessionReviewView.swift:7–443` — the screen to upgrade. Module-banded timeline lives around `timelineStripHiFi` (line 301–307 has the read-only playhead).
- `Piano-Practice-Accompany/Views/SessionReviewView.swift:12` — `@State private var player = AudioPlaybackService()`.
- `Piano-Practice-Accompany/Views/SessionReviewView.swift:158` — module bands are tap-only; extend to show bookmarks.
- `Piano-Practice-Accompany/Views/SessionReviewView.swift:264–276` — "continue past module boundary" toggle; re-check how it interacts with a free-range scrubber.
- `Piano-Practice-Accompany/Services/AudioPlaybackService.swift:48–56` — `play(from:until:)`. Suspicious reset-to-zero: `player.currentTime = safeStart` immediately precedes `player.play()`; `tickTask` (line 87–98) polls `player.currentTime` and may capture the `0` state before the seek lands. **This is likely the "resets to top" bug** — fix by either (a) using `player.play(atTime:)` for atomic seek-and-play, or (b) gating the tick task so it only starts after the first successful `currentTime` read past `safeStart`.
- `Piano-Practice-Accompany/Models/Attempt.swift:3–9` — `AttemptResult` enum (`.clean`, `.rough`, `.solid`, `.mixed`, `.roughOverall`).
- `Piano-Practice-Accompany/Models/Attempt.swift:16, 23, 14, 15` — `startedAt: Date`, `durationSeconds: Int?`, `sessionId`, `moduleId`. Everything needed to place a bookmark is here.
- `Piano-Practice-Accompany/Views/SessionSummaryView.swift:66` — entry point from session summary (keep as-is).
- `Piano-Practice-Accompany/Views/PastSessionsSection.swift:26` — entry point from piece dashboard past-sessions list (keep as-is).

## PM decisions / open questions

1. **Bookmark row — inside the band or below it?** Recommend: **overlaid on the band** as small colored dots, ~6 pt, at the attempt's x-offset, centered vertically. Keeps the timeline height unchanged. If density becomes a problem at short sessions, a future version can shift them to a second row.

2. **Cluster overlapping bookmarks?** Recommend: yes — cluster within ~8 px of each other into a single dot with a tiny count label. Tap still seeks; tap goes to the first attempt in the cluster. Alternative is to spread them vertically; that adds UI noise and breaks the one-band metaphor.

3. **Bookmarks for modules that weren't recorded (partial recording).** Attempts logged after the recording ended (`endReason == .appBackgrounded`) should still appear as dots, but in the greyed-out "no audio" portion of the timeline. Tapping them does nothing (or toasts "No audio for this attempt").

4. **Scrubber during playback — pause on touch, resume on release?** Recommend: keep playing throughout the drag (don't pause). This matches how most audio apps scrub. Users who want precision can tap pause first, then drag.

5. **Reset-to-top fix — seek-and-play or seek-and-hold?** When the user taps a module band or bookmark: if audio is currently playing, seek-and-continue. If paused, seek-and-stay-paused (don't auto-start playback on a tap unless the user was already in play state). Today the behavior auto-starts; this may surprise users. **Confirm which you prefer, but recommendation is seek-and-respect-play-state.**

## Acceptance criteria

1. The module-banded timeline shows attempt bookmarks colored by outcome, positioned at the correct time offsets.
2. Tapping a bookmark seeks audio to that attempt's `startedAt`. The audio begins playing if it was already playing, otherwise stays paused at the new position.
3. Dragging the playhead across the timeline seeks smoothly. On release, playback continues from the new position (if it was playing).
4. The "resets to top" bug is gone: tapping a module band while paused seeks to the module's start and stays at that position — the UI does not momentarily flash `0:00`.
5. The session dashboard shows an inline summary of attempts (counts, per-module breakdown) — all derived, no new data.
6. Partial-recording sessions: attempts outside the recorded range render in the greyed-out zone and do not seek the player on tap.
7. No regressions in existing session review (module tap still plays that module, "continue past module" toggle still works).
8. All entry points from session summary and past-sessions list continue to open the upgraded dashboard.

## Out of scope

- Waveform rendering (still deferred per session-audio addendum).
- Rep-level bookmarks (only attempt-level for v1 of this upgrade — rep-level is too dense).
- Trimming, editing, or annotating the recording.
- A new top-level tab or navigation destination.
- Exporting or sharing a clip.
- Variable-speed playback.
