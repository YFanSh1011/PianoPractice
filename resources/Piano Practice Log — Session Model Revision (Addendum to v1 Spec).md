# Piano Practice Log — Session Model Revision (Addendum to v1 Spec)

This document specifies changes to the session model in the v1 spec. It is an addendum, not a replacement.

All changes here supersede the corresponding sections of the original spec. Anything not mentioned here is unchanged.

---

## 1. Motivation

The original spec modeled a session as a fixed prescribed workout: user starts, tool recommends N segments, user drills them, session auto-ends. This is too rigid for real practice, which is open-ended and contains a mix of structured and unstructured work.

The revised model treats a session as a user-controlled container of practice activity, composed of one or more "modules" (distinct practice modes). The session ends only on explicit user action. This better matches how practice actually happens and captures richer data about what the user did.

---

## 2. Conceptual Model

### 2.1 Session

A **session** is a time-bounded record of practice activity for a single piece. A session has:

- Start time (when user explicitly starts it)
- End time (when user explicitly ends it)
- Total duration (derived)
- One or more modules, in chronological order
- All attempts logged during any of its modules

Sessions do not auto-end. They end only when the user taps "End session."

### 2.2 Module

A **module** is a segment of practice within a session, representing a specific mode of practice. Each module has a kind, a start time, an end time (nil while active), and optionally some context (e.g., which segments were involved).

A session always has exactly one active module at any moment (from the moment the session starts to the moment it ends). Switching modules means ending the current module and starting a new one, atomically.

The four module kinds in v1:

- **Guided practice:** Drilling segments recommended by the engine. This is the "workout" mode. Attempts made here are tied to the guided module.
- **Free practice:** Open-ended practice. No prescribed segments. The user plays whatever they want. No attempts are logged by default, though the user can still trigger a drill on a specific segment if they choose.
- **Segmentation:** Creating or editing segments. User is defining practice structure, not playing.
- **Run-through:** Playing the piece from start to end, optionally with a simple clean/rough outcome. Different from drilling a segment; this is about the whole piece.

Additional module kinds may be added in later versions. The data model should be extensible.

### 2.3 Principle: Session exists from first tap

A session is created the moment the user taps "Start session," even if they do no drills. Time spent reading the score, looking at segments, or thinking between playthroughs is still practice and should be counted.

A session that contains zero attempts is valid and persistent. A session with zero attempts and zero module transitions is also valid (user started, user ended, nothing in between).

---

## 3. Data Model Changes

### 3.1 Revised Session model

Replace the existing `Session` struct with:

```swift
struct Session: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var pieceId: UUID  // sessions are tied to a single piece in v1
    var startedAt: Date
    var endedAt: Date?  // nil while session is active
    var moduleIds: [UUID]  // chronological order; first is initial module
    var attemptIds: [UUID]  // all attempts across all modules
    var note: String?  // optional end-of-session note
}
```

Changes from original:

- Removed `pieceIds: [UUID]` (was a list); replaced with single `pieceId`. v1 sessions are per-piece.
- Added `moduleIds` for ordered references to session modules.
- Added optional `note` for end-of-session reflection.
- `durationSeconds` field removed; derive from `startedAt` and `endedAt` at read time.

### 3.2 New SessionModule model

Add a new struct:

```swift
enum ModuleKind: String, Codable {
    case guidedPractice
    case freePractice
    case segmentation
    case runThrough
}

struct SessionModule: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var sessionId: UUID
    var kind: ModuleKind
    var startedAt: Date
    var endedAt: Date?  // nil while active
    var contextSegmentIds: [UUID]  // segments relevant to this module; empty if N/A
    var attemptIds: [UUID]  // attempts logged during this specific module
    var runThroughResult: AttemptResult?  // only for runThrough modules; nil otherwise
}
```

### 3.3 Attempt model addition

Update `Attempt` to optionally reference its module:

```swift
struct Attempt: Identifiable, Codable, Hashable {
    // ... existing fields ...
    var moduleId: UUID?  // which module this attempt belongs to; nil only if legacy data
}
```

Old attempts (created under v1.0 before this change) have `moduleId = nil` and are still valid. Migration: nothing required; just treat nil as "unattributed."

### 3.4 AppState additions

Add to `AppState`:

```swift
@Observable
final class AppState {
    // ... existing ...
    var sessionModules: [SessionModule] = []

    // Transient state (not persisted):
    var currentSessionId: UUID?
    var currentModuleId: UUID?
}
```

The current session and module are tracked by ID to avoid stale references as data mutates.

### 3.5 Persistence update

Add `sessionModules` to the persisted structure:

```swift
struct PersistedData: Codable {
    var version: Int = 2  // incremented from 1
    var pieces: [Piece]
    var segments: [Segment]
    var sessions: [Session]
    var sessionModules: [SessionModule]  // new
    var attempts: [Attempt]
}
```

### 3.6 Migration from v1 data

When loading persisted data with `version == 1`:

- For each existing session, create a single synthetic `SessionModule` with `kind = .guidedPractice`, covering the full session duration
- Set all attempts in that session to reference the synthetic module
- Set session's `moduleIds = [synthetic module id]`
- Update persisted version to 2

This migration preserves all existing data with no loss.

---

## 4. User Flows — Revised

### 4.1 Starting a session

Replace section 7.7 of the original spec.

**Trigger:** User taps "Start session" button in piece detail view (or a similar prominent affordance).

1. A bottom sheet appears with the title "Start session":
   - Heading: "How would you like to begin?"
   - Three cards (in this order):
     - **Guided practice** — "Drill recommended segments for this piece." Shows a preview of what the engine suggests ("Warm-up + 4 segments").
     - **Free practice** — "Play freely without a prescribed plan."
     - **Browse only** — "Open the piece without starting a session." (This is an escape hatch if user tapped by accident.)
   - Each card is tappable.
2. User taps a card.
3. If "Browse only": no session created, sheet dismisses, piece view stays as-is.
4. If "Guided practice":
   - New `Session` created with `startedAt = now`, `pieceId = current piece`, `moduleIds = []`
   - New `SessionModule` created with `kind = .guidedPractice`, `startedAt = now`
   - Module added to session's `moduleIds`
   - `AppState.currentSessionId` and `currentModuleId` set
   - Sheet dismisses; drill screen opens with the first recommended segment
5. If "Free practice":
   - Session and module created (as above, but `kind = .freePractice`)
   - Sheet dismisses; piece detail view remains visible with session indicator active

### 4.2 During a session — session indicator

A persistent session indicator appears in the UI when a session is active. It shows:

- Elapsed session time (updates every second, e.g., "Session: 12:34")
- Current module kind (subtle label, e.g., "Guided practice")
- A small icon indicating the current module type

Placement: top-right corner of the main content area, visible from any screen related to the current piece (piece detail view, drill screen, segment detail sheet, etc.). Not shown on the library or progress views (those are outside practice flow).

Tapping the indicator opens the session controls panel (section 4.3).

Visual style: unobtrusive. A small rounded capsule, subtle background (e.g., `.thinMaterial` over the content). Does not block content beneath it.

### 4.3 Session controls panel

A popover or sheet that appears when the user taps the session indicator. Contains:

**Current state:**

- Session duration: "23:41"
- Current module: "Guided practice — started 12:30 ago"

**Switch module:**
A grid or list of module options. The current module is indicated (not selectable). Tapping another option switches modules (section 4.4).

Available options:

- Guided practice (disabled if already in guided and no more recommendations are available)
- Free practice
- Segmentation
- Run-through

**End session:**
Primary destructive action at the bottom: "End session" button.

**Dismiss:**
Tapping outside or swiping down dismisses the panel without changing state.

### 4.4 Switching modules

When the user switches modules:

1. The current module's `endedAt` is set to `now`
2. A new `SessionModule` is created with the new kind, `startedAt = now`, linked to the current session
3. `AppState.currentModuleId` updated to the new module
4. UI updates to reflect the new module (session indicator label, any module-specific UI)
5. Behavior changes based on module kind:
   - **Guided practice:** Drill screen opens if recommendations remain; otherwise prompt (section 4.5)
   - **Free practice:** Return to piece detail view; no drill in progress; user plays freely
   - **Segmentation:** Enter segmentation mode on the PDF (existing behavior from original spec, now scoped as a module)
   - **Run-through:** Open run-through mode (section 4.6)

### 4.5 End of guided practice recommendations

When all recommended segments for a guided-practice module have been drilled:

1. Instead of auto-ending the session, a prompt appears:

   > "Recommended segments complete. What's next?"

   Options:
   - **More drills** — engine picks additional segments by priority; guided module continues
   - **Free practice** — switch to free practice module
   - **Run-through** — switch to run-through module
   - **End session** — end the session

2. User picks one; action proceeds accordingly.

If the user picks "More drills," the guided-practice module continues (same module id). The engine generates another set of recommendations, possibly including segments of lower priority, maintenance segments, or previously-skipped segments.

### 4.6 Run-through mode

A new mode added for v1 revision. Run-throughs are a natural piece of serious practice (play the piece from the top, see where it breaks down) and deserve first-class support.

**Entering run-through:**

- User selects "Run-through" from the session controls panel (or from the end-of-guided prompt)
- Run-through screen opens
- PDF reader displays, starting at page 1, zoomed to fit
- Metronome optionally runs at the piece's marked target tempo (or the user's chosen tempo)
- Prominent "Start run-through" button; before tapping, user can set tempo

**During run-through:**

- User plays through the piece from the top
- PDF scrolling is manual (two-finger drag); no auto-scroll in v1
- No per-segment tracking during run-through
- A simple "How did it go?" prompt available at any time via a visible button

**Ending a run-through:**

- User taps "Finished run-through"
- A brief prompt: "How did that go?"
  - Solid — played through cleanly
  - Mixed — some rough spots
  - Rough — significant problems
- User picks one
- `SessionModule.runThroughResult` is set
- Module ends; session continues with a prompt to pick next module

**Data captured:**

- Module duration (implicit from start/end timestamps)
- Run-through result (solid / mixed / rough)
- Optional user notes (text field on the ending prompt, optional)

**What run-through does NOT do in v1:**

- No per-segment tracking during the run (no "at bar 47 I stumbled")
- No audio analysis
- No auto-advance through the score
- No metronome sync to played notes

### 4.7 Ending a session

Trigger: user taps "End session" from the session controls panel.

1. Confirmation: "End this session? X modules, Y minutes."
2. User confirms.
3. `currentModule.endedAt = now` (close active module)
4. `session.endedAt = now`
5. Session summary screen appears (section 4.8)
6. On dismissing summary, user returns to piece detail view with no active session

### 4.8 Session summary screen

Shown after a session ends. Full-screen modal or sheet.

**Contents:**

**Header:**

- "Session complete"
- Date and time
- Piece name
- Duration (e.g., "38 minutes")

**Module breakdown:**
A vertically-ordered list showing the session as a chronological timeline:

```
5:15 PM  Guided practice                    18:32
         • Bars 47-52: 4/5 clean at 85 BPM (→ bump)
         • Bars 53-58: 3/5 clean at 70 BPM (hold)
         • Bars 1-8: warm-up at 95 BPM (complete)

5:34 PM  Free practice                      12:45
         (No structured activity)

5:47 PM  Run-through                        4:23
         Result: Mixed

5:51 PM  Session ended
```

Each module shown with:

- Start time
- Kind label
- Duration
- Relevant activity details (drills, results, etc.)

**Highlights callout:**
Brief highlights extracted from the session:

- "Bumped tempo on 2 segments"
- "Marked 1 segment as done at target"
- "Created 3 new segments"
- Etc.

**Notes field:**
Optional multi-line text area: "How did this session go?" User can type reflections. Saved to `session.note`.

**Actions:**

- "Done" button (primary, dismisses)
- "View full session" (secondary, opens detailed session view in progress section — can be deferred to v1.5)

### 4.9 Free practice module — minimum behavior

Free practice is deliberately minimal in v1.

**During free practice:**

- Piece detail view is visible
- PDF can be scrolled, zoomed
- No active drill
- No required interactions
- Session indicator shows "Free practice"
- User plays whatever they want

**What the user can do during free practice:**

- Tap any existing segment in the panel to view its details
- Tap a segment to start a drill on it (this creates an attempt but does not switch modules — see section 4.10)
- Scroll the PDF
- Create new segments (switches to segmentation module)
- Switch to another module

**What the user cannot do:**

- Nothing specific to free practice mode; it's the most permissive mode

### 4.10 Ad-hoc drilling within free practice

If the user is in free practice and wants to drill a specific segment (without switching to guided mode formally):

1. User taps a segment in the panel
2. Segment detail sheet opens
3. Sheet includes a "Start drill" button
4. Tapping "Start drill" opens the drill screen for that segment
5. The attempt is logged against the current free-practice module (`moduleId = freePractice module id`)
6. When drill ends, user returns to piece view; still in free practice module

This preserves the "free practice" mode (no module switch) while allowing ad-hoc drilling. The resulting attempts are attributed to the free-practice module in session data, which is semantically accurate.

### 4.11 Creating segments mid-session

If the user wants to create a new segment during any module:

1. User taps "Create segments" (available in piece detail view and segments panel)
2. If current module is not segmentation:
   - Current module's `endedAt = now`
   - New segmentation module starts
3. User draws rectangles (existing segmentation behavior)
4. User taps "Done"
5. Segmentation module ends
6. A prompt appears: "Return to [previous module]?" with options:
   - Return to guided practice (if that was previous)
   - Return to free practice (if that was previous)
   - Start guided practice
   - End session
7. User picks; session continues with chosen module

This makes segmentation a first-class practice activity, which matches reality — sometimes mid-practice you notice a passage needs its own segment, and carving it out is part of the practice work.

---

## 5. UI Specifications — Additions and Changes

### 5.1 Piece detail view — session indicator

Add a session indicator capsule to the top-right of the piece detail view when a session is active. See section 4.2.

When no session is active: the "Practice" button appears (existing). Tapping it opens the "Start session" sheet (section 4.1).

When a session is active: the "Practice" button is replaced by the session indicator. Tapping the indicator opens session controls.

### 5.2 Session controls panel

A new popover/sheet UI element (section 4.3). Implementation detail: use a `.sheet` modifier with `.presentationDetents([.medium])` so it doesn't take the whole screen.

Layout:

```
┌─────────────────────────────────────┐
│  ● Guided practice                  │
│    Started 12:30 ago                │
│                                     │
│  Session: 23:41                     │
│                                     │
│  ─── Switch module ───              │
│                                     │
│  [Free practice]                    │
│  [Segmentation]                     │
│  [Run-through]                      │
│                                     │
│  ─────────────────────              │
│                                     │
│  [ End session ]                    │
└─────────────────────────────────────┘
```

### 5.3 Drill screen — end-of-recommendations prompt

When the user completes all recommended segments in a guided module, instead of returning to piece view, show the prompt from section 4.5 as a full-screen takeover or large sheet:

```
┌─────────────────────────────────────────────┐
│                                             │
│    Recommended segments complete            │
│                                             │
│    You drilled 5 segments in 18 minutes.    │
│                                             │
│    What's next?                             │
│                                             │
│    [ More drills ]                          │
│    [ Free practice ]                        │
│    [ Run-through ]                          │
│                                             │
│    [ End session ]                          │
│                                             │
└─────────────────────────────────────────────┘
```

User's choice routes to the appropriate next module or ends the session.

### 5.4 Run-through screen

New screen for v1 revision.

Layout:

```
┌─────────────────────────────────────────────────┐
│ [End session]        Run-through      Tempo [85]│
├─────────────────────────────────────────────────┤
│                                                 │
│   [ Full PDF, scrollable,                       │
│     starts at page 1,                           │
│     no zoom restrictions ]                      │
│                                                 │
│                                                 │
├─────────────────────────────────────────────────┤
│  [ Finished run-through ]                       │
└─────────────────────────────────────────────────┘
```

**Components:**

- Top bar: end session (left), "Run-through" title (center), tempo control (right)
- Main area: PDF reader, starts at page 1, full width
- Bottom bar: prominent "Finished run-through" button

**Run-through result prompt:**
Tapping "Finished run-through" brings up a small modal:

```
┌─────────────────────────────┐
│  How did that go?           │
│                             │
│  [ Solid  ]                 │
│  [ Mixed  ]                 │
│  [ Rough  ]                 │
│                             │
│  Notes (optional):          │
│  [ ___________________  ]   │
│                             │
│  [ Save ]   [ Cancel ]      │
└─────────────────────────────┘
```

On "Save": result recorded, module ends, prompt dismisses, session continues with mode-pick prompt.

### 5.5 Session summary screen

See section 4.8. Implementation: full-screen modal on session end, dismissible with "Done" button.

### 5.6 Progress view — session timeline

In the progress view (section 8.5 of original spec), update the "Recent sessions" list to support expandable session details:

- Each session row shows: date, piece, duration, module count
- Tapping a row expands to show the module timeline for that session (same format as session summary)
- Collapse on re-tap

This gives users a way to review past sessions at any granularity: quick glance from the list, deeper view with a tap.

---

## 6. Recommendation Engine — Changes

### 6.1 Session-scoped recommendations

The recommendation engine currently produces a flat recommended-session list. With the new model:

- At the start of a guided module, the engine produces an initial recommendation list
- When the initial list is exhausted and user chooses "More drills," the engine produces additional recommendations (lower priority, maintenance segments, new segments not yet practiced, etc.)
- Recommendations within a single guided module may draw from multiple pieces in the future (v1.5+), but for v1, stay scoped to the session's piece

### 6.2 "More drills" logic

When user taps "More drills" at the end of a recommendation list:

1. Engine re-runs priority scoring
2. Segments already drilled in this session have reduced priority (multiply by 0.5)
3. Top 3-5 segments picked
4. If fewer than 3 segments exist (all drilled extensively), engine returns what's available and the app proceeds with a smaller set

This prevents infinite loops of drilling the same segment over and over while still allowing deep practice on pieces with few segments.

### 6.3 Engine knows about modules

Minor addition: the engine should be aware of which attempts came from which module when computing state. Attempts from guided-practice modules are weighted normally. Attempts from free-practice ad-hoc drills are also counted but could be tagged differently in future analysis.

For v1, all attempts contribute equally regardless of their module. Tagging is preserved in data for future use.

---

## 7. Pedagogy Considerations

### 7.1 Free practice is valuable

Free practice is not a "failure to follow the plan." It's a legitimate mode of practice. Exploration, sight-reading, improvisation, working on repertoire outside the current structured plan — these are all valuable. The tool should not implicitly judge free practice as less valuable than guided practice.

Implication for UI: no scolding language like "you spent X minutes in unstructured practice." Just factual: "X minutes of free practice, Y minutes of guided practice."

### 7.2 Modules are descriptive, not prescriptive

The modules are categories for later review, not prescriptions the user must follow. User can skip through modules rapidly, spend 30 seconds in one and 20 minutes in another, or stay in one the whole session. All are valid. Data capture is the goal, not behavior modification.

### 7.3 The session as a retrospective artifact

The most valuable thing about a session-with-modules is what you can look at afterwards. A week of sessions shows patterns: "I mostly do guided when I have time, free when I'm tired." That's actionable self-knowledge. V1 should capture the data cleanly even if it doesn't yet surface the insights — those come in v1.5+.

---

## 8. Non-Goals for This Revision

Things NOT being added:

- ❌ Module-specific tracking features beyond what's listed (no per-module stats yet)
- ❌ Cross-piece sessions (v1 sessions are per-piece)
- ❌ Multi-user or collaborative sessions
- ❌ Session templates ("always start with 5 min free practice")
- ❌ Module time budgets ("spend 20 min on guided")
- ❌ Forced module sequences
- ❌ Timer-based auto-end of session
- ❌ Inactivity detection ("you haven't played in 5 min — end session?")
- ❌ Recording audio during sessions
- ❌ Transcription or analysis of what was played
- ❌ Aggregate analytics across many sessions (deferred to v1.5)

---

## 9. Implementation Approach

Since v1 is already coded, this is an incremental change. Suggested phasing:

### Phase A: Data model (2 hours)

- Add `SessionModule` struct
- Update `Session` to reference modules
- Add `moduleId` to `Attempt`
- Update persistence version to 2
- Write migration from v1 persisted data

### Phase B: Session lifecycle changes (3 hours)

- "Start session" now shows the mode-picker sheet (section 4.1)
- Session and initial module created together
- Remove auto-end logic
- Add "End session" action in session controls

### Phase C: Session controls panel (3 hours)

- Session indicator in piece detail view
- Tap opens session controls panel
- Module-switching logic (close current, open new)
- Existing drill flow integrates with guided-practice module

### Phase D: Free practice module (1-2 hours)

- Free practice UI is mostly "absence of UI" — piece detail view with session indicator
- Ad-hoc drilling within free practice (attempts tagged to free module)

### Phase E: Run-through module (3-4 hours)

- New run-through screen
- Full-PDF display
- End prompt with solid/mixed/rough
- Run-through result stored on module

### Phase F: Segmentation-as-module (1-2 hours)

- Existing segmentation behavior wrapped in module boundaries
- Return-to-previous-module prompt after segmentation

### Phase G: End-of-recommendations prompt (2 hours)

- When guided module runs out of segments, show prompt instead of ending session
- Wire up "More drills" / "Free practice" / "Run-through" / "End session" actions

### Phase H: Session summary (3 hours)

- Summary screen on session end
- Module breakdown timeline
- Highlights extraction
- Notes field

### Phase I: Progress view update (2 hours)

- Expandable session rows in recent sessions list
- Show module timeline when expanded

### Total: 20-25 hours

This is additive to the existing v1 work. Don't need to rewrite anything; most changes are additions or small refactors.

---

## 10. Acceptance Criteria for Revision Complete

This revision is done when the user can:

1. Start a session by picking a mode (guided / free / browse-only)
2. See a persistent session indicator showing elapsed time and current module
3. Open session controls to switch modules mid-session
4. Complete guided recommendations and be prompted for what's next (rather than auto-end)
5. Do free practice with minimal UI friction; optionally drill segments ad-hoc
6. Create new segments mid-session and return to previous mode
7. Do a run-through of the piece with a simple post-play assessment
8. Explicitly end a session via session controls
9. See a session summary with module timeline and highlights
10. Review past sessions in the progress view with expandable module details
11. Session data migrates cleanly from v1.0 storage without loss

---

_End of revision spec. This document, combined with the original v1 spec, forms the complete specification for the practice log app including the session model revision._
