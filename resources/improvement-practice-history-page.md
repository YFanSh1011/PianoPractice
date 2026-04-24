# Practice History — Dedicated Page

**Type:** Improvement (new surface)
**Reporter:** developer
**Priority:** medium — unblocks cross-piece session review discovery and lets the Home dashboard stay lean
**Status:** ready for engineering

## Problem

Session review (per-session dashboard with attempt bookmarks, scrubber, module timeline) exists and works, but browsing sessions across pieces is poor today:

- **Home → "Recent sessions"** shows only the last 5 and just expands each row inline — no navigation to the review dashboard (now corrected to point to the review, but capped at 5 rows is not a history browser).
- **Piece dashboard → "Past sessions"** is per-piece; cross-piece review requires navigating into each piece in turn.
- **Session summary** shows only the session you just finished.

There is no single place to browse, filter, and review your full practice history. Adding more rows/features to Home conflicts with the practice-first principle: Home should foreground action, not paging.

## Expected behavior

A dedicated **Practice History** surface, reached by tap (not a new tab, not a new top-level navigation destination). One place to find any past session regardless of which piece it belongs to, with filters to narrow down, and a direct tap-through to each session's review dashboard.

### Not a new tab

Explicitly **not** a TabView, NavigationSplitView sidebar, or fourth piece surface. Reasons:

- The app's no-tab posture is set (see `CLAUDE.md` Product principles §3 — small surface area).
- Practice History is a *reflection* surface. It should be one tap away, not in the chrome on every screen.
- The user is unlikely to switch between Home and History mid-session; Home is the practice launch pad, History is consulted later.

Instead: a push destination reached via a "See all sessions →" entry from the places that already link to sessions.

## Layout

Single scrollable page. Push destination (`NavigationStack` push), not a modal sheet.

```
┌──────────────────────────────────────────────────┐
│ ‹ Home                    Practice history      │
├──────────────────────────────────────────────────┤
│ 42 sessions · 18h 24m total · 12-day streak     │   ← aggregate strip
├──────────────────────────────────────────────────┤
│ [All pieces ▾] [Any date ▾] [Any module ▾] [🔊]  │   ← filter chips
├──────────────────────────────────────────────────┤
│ Apr 21 · 10:14 AM                                │
│ Bach Prelude · 38 min · guided · free    🔊 ›   │
│ ─────────────────────────────────────────────   │
│ Apr 20 · 8:02 PM                                 │
│ Debussy L'isle · 22 min · run-through       ›   │
│ ...                                              │
└──────────────────────────────────────────────────┘
```

### Aggregate strip (top)

A single line of three numbers, derived from the current filtered result set:

- Total sessions.
- Total practice duration (sum of `session.durationSeconds`).
- Current consecutive-day streak — **only shown when no filter is active**, since a filtered streak is confusing. Reuse `WeeklyHeadlineStrip`'s streak math (`HomeView.swift`).

Style: `KPI` tiles at most, probably just three mono-digit text blocks in one row. Not a hero.

### Filter chips

Horizontal row of chips, each a menu / picker. v1.5 filters:

1. **Piece** — "All pieces" or pick one. Options sourced from `state.pieces` sorted by `lastPracticedAt` desc.
2. **Date range** — "Any date" / "Last 7 days" / "Last 30 days" / "This year". No custom range picker in v1.5.
3. **Module kind** — "Any module" / "Guided" / "Free" / "Run-through" / "Segmentation". Filters to sessions that contain at least one module of that kind.
4. **With audio** — a single toggle chip (🔊). When on, restricts to sessions with `AudioRecording.fileExists`.

Filters combine with AND. Tapping a chip cycles it through a menu; an active filter shows its chosen value; a bulk "Clear filters" link appears only when any filter is active.

### Session rows

Reuse `PastSessionRow` from `PastSessionsSection.swift` exactly as-is. It already shows date, piece name (via lookup), duration, module summary, and an audio indicator. It already presents `SessionReviewView` via a tap callback.

Rows are not grouped by day in v1.5 (kept flat and simple); grouping can come later if the list gets unwieldy.

Empty state: when the filters exclude everything, show a small muted line — "No sessions match these filters." When the user has no sessions at all, show — "No practice sessions yet. Start a session from Home to begin logging."

## Entry points

1. **From Home's "Recent sessions" section** — replace the "Recent sessions" section header with a tappable row: `Recent sessions →` that pushes Practice History. The inline 5-row preview stays (for glanceability); tapping a row opens the per-session review directly, tapping the header pushes History.

2. **From the piece dashboard's "Past sessions" section** — same pattern: tappable header `Past sessions →` that pushes Practice History *pre-filtered to this piece*.

3. **(Optional)** From the session summary's "Done" exit, if we want to encourage history as a habit. I'd skip this for v1.5 — users finishing a session just want to go home. Don't clutter.

No entry from Settings (Settings is for configuration, not content).

## PM decisions / open questions

1. **Pre-filtering from the piece dashboard.** When entering Practice History from a piece dashboard, we arrive pre-filtered to that piece. Is the filter pre-set but user-modifiable (they can clear and see all), or locked to the piece? **Recommend: pre-set and modifiable.** Users who tap in from a piece usually want "more of this piece's sessions" but may also want to flip to see all — one tap away shouldn't be three.

2. **Sort order.** Newest first is obvious for the unfiltered view. With a date-range filter, still newest first. No user-facing sort picker in v1.5 — keep it simple.

3. **Searchability.** No free-text search in v1.5. Session notes are searchable data but searching is non-trivial UX. Defer.

4. **Pagination / virtualization.** `ForEach` over an unbounded list will scale poorly if you have hundreds of sessions, but you won't have that many in v1.5. No virtualization needed — revisit when someone has >500 sessions.

## Grounding — file:line pointers

- `Piano-Practice-Accompany/Views/HomeView.swift:101–103` — the current `recentSessionsSection`. Add a tappable "See all →" header here.
- `Piano-Practice-Accompany/Views/DashboardComponents.swift:83–171` — `SessionRow` (inline-expanding version used on Home). After this change, `SessionRow` can be replaced on Home by `PastSessionRow` for consistency (both surfaces point to the same review page), or kept as the Home "glance" row while the History page uses `PastSessionRow`. Engineer's call — prefer replacing for consistency.
- `Piano-Practice-Accompany/Views/PastSessionsSection.swift:4–34` — `PastSessionsSection`. Reuse `PastSessionRow` directly on the History page. Also update this file's section header to be tappable → push History pre-filtered to this piece.
- `Piano-Practice-Accompany/Views/PieceDetailView.swift` / `DashboardPanelView.swift:58` — existing `SessionReviewView` sheet entry. History page should use the same sheet (or a push if we unify later).
- `Piano-Practice-Accompany/Models/AppState.swift` — `sessions`, `pieces`, `modules(for:)`, `attemptsInSession(_:)` — all filter inputs.
- **New file:** `Piano-Practice-Accompany/Views/PracticeHistoryView.swift`.

## Acceptance criteria

1. A new `PracticeHistoryView` exists as a push destination (not a sheet, not a new tab).
2. The Home "Recent sessions" section has a tappable header that pushes History unfiltered.
3. The piece dashboard's "Past sessions" section has a tappable header that pushes History pre-filtered to that piece.
4. The aggregate strip renders three numbers (sessions, total duration, streak) derived from the current filter result set. Streak is hidden when any filter is active.
5. Four filter chips work independently and combine with AND: piece, date range, module kind, has-audio. A "Clear filters" link appears when any filter is active.
6. Session rows reuse `PastSessionRow`; tapping a row opens `SessionReviewView` for that session as a sheet (unchanged behavior).
7. Empty states match §layout above.
8. Back navigation returns to the push source (Home or the piece dashboard) with the filter state preserved during the navigation back and cleared on subsequent fresh pushes.

## Out of scope

- Free-text search across session notes.
- Custom date-range picker (beyond the preset buckets).
- Export / share.
- Charts, trendlines, clean-rate-over-time — all belong in a separate "Stats" surface if we ever build one.
- Grouping rows by day.
- A TabView, NavigationSplitView sidebar, or any other top-level navigation change.
- Multi-session bulk actions (multi-delete, multi-export).
