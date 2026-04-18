# Piano Practice Log — Piece Default View Revision (Addendum to v1 Spec)

This document specifies the default view, edit-mode placement, and segment-stats surface for a piece. It is an addendum to the v1 spec and the Session Model Revision addendum. Anything not mentioned here is unchanged.

---

## 1. Motivation

Today, tapping a piece lands the user in segmentation/edit mode: the PDF is draw-ready, the side panel shows editing controls, and practice requires an explicit toolbar tap to "Start session." Three problems:

1. **Wrong default for the common case.** The dominant intent on opening a piece is "I want to practice now," not "I want to edit segments." Greeting users with edit affordances adds friction and is confusing on repeat visits when the piece is already segmented.
2. **No read-only view of segments.** There is no surface for browsing segment stats (clean rate, last tempo, attempt count, recommendation rationale) without entering an editing or practicing mode. Users who want to inspect "what does this segment look like" have nowhere to go.
3. **Edit mode is overweight for a secondary task.** Segmentation is load-bearing but infrequent. It should be reachable, not foregrounded.

The v1 spec already records the intent: *"Dashboard as piece default view. Edit mode secondary, practice prominent."* This addendum specifies what that dashboard is.

---

## 2. Three Surfaces for a Piece

A piece has exactly three surfaces. The user is always in one of them.

| Surface | Purpose | Writes segments? | Writes attempts? |
|---|---|---|---|
| **Dashboard** (default) | Browse + inspect. Launch practice. | No | No |
| **Session** | Active practice (guided / free / run-through) | No | Yes |
| **Edit** | Create, modify, or delete segments | Yes | No |

Transitions:

- **Dashboard → Session:** user taps "Start session" (as today). Session surface replaces dashboard until the user ends the session.
- **Dashboard → Edit:** user taps "Edit segments" from the dashboard. Explicit entry, explicit exit.
- **Session → Edit:** only via the existing segmentation-module flow (the session-model addendum already specifies this). Not initiated from the dashboard while a session is running.
- **Edit → Dashboard:** user taps "Done" or navigates back. No implicit save prompts; changes are persisted live as today.

The dashboard is the landing surface when a piece is opened from the library. A user who ends a session returns to the dashboard. A user who exits edit mode returns to the dashboard.

---

## 3. Dashboard Surface

### 3.1 Layout

Two-pane layout, reusing the existing split from `PieceDetailView`:

- **Left pane (PDF):** the sheet music, scrollable and zoomable. Segments are rendered as highlighted overlays (colored rectangles, tinted at reduced opacity so the notation remains legible). No drawing controls. No pencil affordance. Tapping a segment highlights it and drives the right pane.
- **Right pane (segment panel):** a list of all segments for the piece in geometric order. Tapping a segment row scrolls the PDF to that segment and populates the detail area. The selected segment's stats and recommendation are shown inline (see §3.3).

The piece's metadata (title, composer, tempo, time signature) remains in the header/toolbar area as today.

### 3.2 Primary actions

The dashboard has two primary actions, both prominent:

- **Start session** — toolbar button, same affordance as today. This is the dominant action.
- **Edit segments** — secondary toolbar button or right-pane header affordance. Enters the Edit surface.

Tertiary actions (piece meta edit, delete piece) stay in the existing overflow menu.

### 3.3 Segment stats (inline, not a separate browser)

When a segment is selected on the dashboard, the right pane shows:

- **Identity:** position-based name (e.g., "System 2, bars 5–8"), multi-region indicator if applicable.
- **Drill config:** mode (rep vs. time), target (count or duration), current tempo, tempo increment.
- **Progress signals:** attempts logged, clean rate at current tempo, last-attempt outcome, last-attempt timestamp.
- **Recommendation rationale:** what the engine would say about this segment right now ("Ready to advance: clean rate 85% at 80 BPM over last 5 attempts"). Read-only; acting on the recommendation still requires starting a session.

This inline panel replaces the idea of a separate "browse" surface. Keep the initial surface area small — these fields only. Charts, histories, and comparisons are **not in scope** for this revision (see §6).

### 3.4 Empty state

A piece with zero segments shows a dashboard with an empty segment list and a prominent "Add segments" call-to-action that enters the Edit surface. "Start session" remains available and launches a free-practice module (consistent with the session-model addendum's free-practice treatment). No modal nag.

---

## 4. Edit Surface

Edit is the current segmentation UI, reached deliberately rather than by default.

- Entered via "Edit segments" from the dashboard.
- Exited via a visible "Done" affordance that returns to the dashboard.
- All current segmentation gestures (two-finger pan, one-finger draw, bar-number tap-to-type, tempo tap-to-type) are preserved unchanged.
- The right pane in Edit mode shows per-segment configuration (as today), not the stats panel from §3.3.

No new edit capabilities are introduced in this revision. The only change is that Edit is no longer the landing surface.

---

## 5. Implementation Notes (Non-Binding)

For the implementation agent. These are suggestions, not requirements — the tech lead may structure the code differently.

- Introduce an explicit `PieceSurface` enum (`.dashboard | .session | .edit`) in `PieceDetailView` or an adjacent view-model. The view branches on this rather than on scattered booleans.
- The current `PieceDetailView` HStack split can be retained. The right pane's content switches based on surface:
  - Dashboard → segment list + selected-segment stats
  - Session → existing session controls / drill UI
  - Edit → existing segmentation/config controls
- The PDF view's gesture set should be driven by surface: drawing is enabled only in Edit.
- Highlight rendering (colored translucent overlays for segments) should be available in Dashboard and Session surfaces; Edit mode keeps its current stronger strokes for authoring clarity.
- Preserve the existing navigation model (piece selection via `state.selectedPieceId`). This revision is a within-piece UI change, not a routing change.

---

## 6. Non-Goals

Explicitly out of scope for this revision:

- Charts, trendlines, or historical views of segment stats.
- A separate full-screen segment browser or stats screen.
- Cross-segment comparison UI.
- Changes to the session model, module model, or recommendation engine.
- Changes to segmentation gestures or segment data shape.
- Onboarding overlays, first-run tutorials, or coach marks.
- A "compact" or "expanded" dashboard toggle. One layout.

If any of these become load-bearing later, they warrant their own addendum.

---

## 7. Acceptance Criteria

A build satisfies this addendum when:

1. Opening a piece from the library lands on the dashboard (no drawing affordances visible, no edit controls in the right pane).
2. "Start session" is reachable in one tap from the dashboard and unchanged in behavior.
3. "Edit segments" is reachable in one tap from the dashboard and enters the full existing segmentation UI.
4. Tapping a segment on the dashboard (either on the PDF or in the list) selects it, scrolls it into view, and populates the stats panel described in §3.3.
5. Ending a session returns to the dashboard for the same piece.
6. Exiting edit mode returns to the dashboard for the same piece.
7. A piece with zero segments shows the empty state in §3.4 and can still start a free-practice session.
