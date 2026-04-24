# Lenient Mastery — Cap-Based Advancement with Shorter Review Interval

**Type:** Improvement (new mechanic in recommendation engine + Segment model)
**Reporter:** developer (dog-food, 2026-04-24)
**Priority:** medium-high — the strict 5-consec rule is a meaningful friction point; user reports feeling "stuck" on a segment
**Status:** ready for engineering

## Problem

The current advancement rule is strict: a segment progresses when the user logs **5 consecutive clean reps** at the current tempo. If the user's accuracy plateaus at ~80 % but never strings 5 in a row, the segment is pinned forever. This punishes segments that are "mostly solid but not perfect" — a real state in piano practice, especially at challenging tempos.

The user wants an **upper cap**: after N attempts at the current tempo, the segment may advance regardless of the 5-consec streak, but is marked with **lower mastery** so the recommendation engine resurfaces it sooner and more often. This is the Anki "graduating card with lower ease" pattern — advance without strict mastery, but pay for it with a shorter review interval.

## User stories

- **US-1:** *As a pianist who's been grinding the same segment for 12 attempts at 88 BPM with a ~75 % clean-rate, I want the app to let me move forward at the next tempo, knowing I'll see this segment again soon.*
- **US-2:** *As a pianist reviewing my dashboard, I want a quick visual indicator of which segments are "solid" versus "lenient" so I know where my real mastery lives.*
- **US-3:** *As a pianist, if I re-attempt a lenient segment and nail it repeatedly, I want the app to promote it back to solid without me configuring anything.*

## Proposed rule

1. **Cap:** After **15 attempts** at the current tempo (the user floated 15 or 20 — 15 is chosen as more generous, consistent with the "don't grind forever" principle; flip if preferred), the rep-completion prompt offers a new option: **Advance (lenient)**. Choosing it moves the segment to the next tempo increment and marks it `.lenient`.

2. **5-consec remains the preferred path.** If the user gets 5-consec at any attempt in the window, they advance via the existing `.solid` path. The cap is a fallback, not a replacement.

3. **Lenient mastery shortens the review interval.** Concretely:
   - Segments with `mastery == .lenient` rank **above** `.solid` segments in the next-session recommendation priority for the **next 3 sessions** after the lenient advancement.
   - After 3 sessions with no rough attempt at the new tempo, the segment auto-promotes to `.solid`.
   - A rough attempt at the new tempo resets the 3-session counter but does not drop tempo or un-advance.

4. **User-visible signal.** Segment rows on the piece dashboard show a small `lenient` pill when in that state. No modal, no nag.

## Data model addition

New field on `Segment`:

```swift
// Piano-Practice-Accompany/Models/Segment.swift
enum MasteryLevel: String, Codable {
    case solid      // default; earned via 5-consec or pre-advancement
    case lenient    // advanced via attempt cap
}

var mastery: MasteryLevel = .solid
var leniencyRemainingSessions: Int = 0   // countdown to auto-promote; 0 when .solid
```

Migration: existing segments default to `.solid` with `leniencyRemainingSessions = 0`. No explicit migration code needed — `Codable` decode of old data with default values works.

## Recommendation-engine changes

- `Piano-Practice-Accompany/Services/RecommendationEngine.swift:19–57` — introduce a priority-boost multiplier on segments with `mastery == .lenient && leniencyRemainingSessions > 0`. Concrete multiplier: double the segment's base priority for the next 3 sessions, then revert.
- After a session ends, decrement `leniencyRemainingSessions` for every lenient segment that had no rough attempt at its current tempo in that session. When the counter reaches 0 and there was no rough attempt in that session, promote to `.solid`.
- A rough attempt in a session resets `leniencyRemainingSessions` to 3 (does not change `mastery`).

## UI changes

- **Rep-completion prompt** (`DrillScreen.swift:645–680`) gains a new choice row: **Advance (lenient)**, visible only when attempt-count-at-current-tempo ≥ 15 and 5-consec has not been achieved. Distinguished visually from the solid `Bump` option — e.g. outlined button rather than filled, subtle label.
- **Piece dashboard segment row** — small pill tag reading `lenient` next to the tempo, hidden when `.solid`. Uses existing `Pill` component.
- No global setting, no toggle in Settings.

## Acceptance criteria

1. After 15 attempts on a segment at the current tempo without a 5-consec streak, the rep-completion prompt surfaces an **Advance (lenient)** option alongside `Keep` / `Drop` (no `Bump` since no solid earning).
2. Choosing **Advance (lenient)**:
   - Sets `segment.mastery = .lenient`.
   - Sets `segment.leniencyRemainingSessions = 3`.
   - Advances `segment.currentTempo` by the same increment as the solid `Bump` would have.
   - Persists via `state.updateSegment(...)` — confirm by cold-reopen.
3. Segments with `.lenient` mastery rank above `.solid` segments in the drill recommendation list for the next 3 sessions.
4. A session with no rough attempt at the advanced tempo decrements `leniencyRemainingSessions` by 1. A session with any rough attempt at the advanced tempo resets it back to 3.
5. When `leniencyRemainingSessions` reaches 0 and the session had no rough attempt, `mastery` auto-promotes to `.solid`. Pill disappears on the dashboard.
6. Dashboard renders a subtle `lenient` pill beside the segment's tempo when applicable.
7. The 5-consec rule is unchanged — it still earns `.solid` mastery on advancement.
8. Cold-launch, session-end, and mid-session state transitions are all persisted correctly.

## Non-goals

- Full spaced-repetition scheduling with per-card intervals.
- User-configurable cap threshold or leniency window.
- Multi-tier mastery (`.bronze` / `.silver` / `.gold`) — two tiers only.
- Changing the 80 %/60 % clean-rate thresholds.
- Lenient advancement for time-mode drills — v1 of this spec is rep-mode only; extend to time-mode later if needed.
- Auto-demoting `.solid` back to `.lenient` on future rough attempts (once promoted, stay promoted).

## Open questions

None pre-committed as recommendations in this spec. Flip any of:
- Cap threshold (15 → 20)
- Leniency window (3 sessions → longer)
- Auto-promotion rule (rough attempt resets vs. un-advances)

before the engineer starts.
