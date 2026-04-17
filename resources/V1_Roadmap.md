# Piano Practice Log — v1 Specification

An iPad-native practice log for piano, built around PDF-highlighted segments, tempo-based progression tracking, and minimal-friction session recommendations.

This document is the complete specification for v1. It is written to be handed to a coding agent (Claude Code) that will execute the implementation. It assumes no prior context from the design conversation that produced it.

---

## 1. Context & Philosophy

### 1.1 What this product is

A practice log for piano students working on specific repertoire. The tool externalizes the decisions and tracking that normally clog up working memory during practice: what to work on today, at what tempo, for how long, when to advance, when to consolidate.

The product is modeled after gym workout tracking apps — the methodology is progressive overload applied to tempo progression on segments of music. Like a workout app, it prescribes the session, logs the results, and adjusts recommendations based on history.

### 1.2 What this product is NOT

This is deliberately not a notation editor. It does not parse, render, or manipulate musical notation. It does not use MusicXML. It does not perform OMR (optical music recognition). It does not analyze audio.

The tool's relationship to the score is: the user imports a PDF of the piece they're practicing, highlights regions of interest (practice segments), and the tool tracks practice against those regions. The PDF is displayed as an image; the rectangles are the segments. No musical understanding required on the tool's part.

### 1.3 Target user

One user: the developer building it, or equivalent serious piano students. This is a personal-first tool. If others find it useful, great; for v1, the design target is "does this serve my own practice."

The assumed user profile:

- Intermediate-to-advanced piano student
- Practices daily or near-daily
- Works on specific pieces (not sight-reading sessions)
- Has scores as PDFs (from IMSLP, publishers, OMR output, scans)
- Wants structured practice but has failed to maintain manual systems

### 1.4 Core design principles

**Respect the cognitive states of practice.** Piano practice has two modes: playing (high cognitive load, attention on hands/score/sound) and transition (low load, between segments or reps). The tool does all its work during transition states. It never demands attention during playing.

**Bulk configuration, lazy refinement.** Users define practice structure (segments, tempos) in rough form quickly, then refine over time as they practice. No forced upfront configuration.

**Direct manipulation on the score.** Segments are defined by drawing rectangles on the PDF. What you see is what you practice. No bar-number entry, no abstraction layer between the score and the practice structure.

**Geometric sorting instead of manual ordering.** Segments order themselves by position on the page (reading order). Users never manage a sort field.

**Pedagogy encoded as recommendations, not rules.** The tool suggests what to work on and what tempo to try. Users can always override. The tool learns from overrides; it doesn't punish them.

**Local-first, private, free.** All data stays on the device. No accounts. No cloud. No payment.

### 1.5 Visual and interaction aesthetic

iPad-native. System fonts, system colors (supporting Dark Mode). Minimal chrome. Direct manipulation where possible. Physical, responsive animations. Respects the iPad convention that the content is the interface.

Not in scope: custom themes, branded color schemes, custom iconography, gamification (badges, streaks, levels), onboarding flows, tutorials.

---

## 2. Scope

### 2.1 In scope for v1

**Piece management:**

- Import PDFs from Files app, iCloud, etc.
- Library of pieces with thumbnails and metadata
- Piece detail view with PDF reader and segments panel
- Delete pieces (with confirmation)

**Segment definition:**

- Draw rectangles on PDF pages to define practice segments
- Multi-region segments (a single segment can span multiple rectangles, including across systems or pages)
- Automatic naming based on bar-number OCR (when available) or position
- Automatic musical-order sorting based on geometric position
- Edit, delete, rename segments
- Configure target tempo, drill mode per segment

**Merge concept:**

- Adjacent atomic segments can be merged into a combined segment for transition practice
- Merged segments have their own tempo progression, treated like regular segments but with child references
- Unmerge (delete merged segment, keep children)

**Drill modes:**

- Rep mode: play N consecutive clean reps; tap clean/rough per rep
- Time mode: play for T seconds; single self-assessment at end
- Per-segment default mode; per-drill override available
- Default to rep mode with 5-rep target; time mode default 60 seconds

**Practice sessions:**

- "Today's session" view with recommended segments
- Session flow: warm-up → push segments → optional whole-piece run
- During drill: PDF displayed, metronome running, minimal interaction
- Per-segment and per-session logging

**Progression engine:**

- Clean-rate-driven tempo adjustment (≥80% bump, 60-80% hold, <60% regress)
- Staleness-weighted priority for session recommendations
- "Done at target" state after 3 sessions at target with high clean-rate
- Maintenance mode for done segments (reduced rotation frequency)

**Built-in metronome:**

- Audio click at the current segment's tempo
- Auto-starts when drill begins; stops at drill end
- User can adjust tempo within drill (affects this drill only, not stored)

**Progress visualization:**

- Per-segment: tempo-over-time chart, attempt history
- Per-piece: readiness percentage (segments at target), active/done/maintenance counts
- Per-session: calendar-style session history

**Experimental features (with graceful degradation):**

- Tempo OCR from PDF first page
- Bar-number OCR for automatic segment naming

**Persistence:**

- Local JSON file in app Documents directory
- Autosave on every change (debounced)

### 2.2 Out of scope for v1

Explicitly not building these:

- Any notation rendering (no drawing of notes, staves, clefs)
- MusicXML parsing, import, or export
- OMR (converting PDFs to notation data)
- Audio analysis (no pitch detection, no automatic rep counting)
- Playback of the music (tool doesn't know the notes)
- Scale/arpeggio generation for warm-up
- Multiple voices, hand-separate practice modes
- Apple Pencil-specific features (works with finger input)
- iCloud sync, cross-device state
- User accounts, authentication, sharing
- Teacher/student features, collaboration
- Undo/redo system (segments are easy to redraw; deferred)
- Copy/paste of segments (use redraw)
- Settings screen beyond the bare minimum
- Onboarding, tutorials, help overlays
- Analytics, telemetry, crash reporting (assume it works; debug in person)
- Notifications, reminders
- iPhone support (iPad only for v1)
- Portrait orientation on iPad (landscape only)

### 2.3 Deferred to v1.5 or later

These are legitimate future features, not current work:

- iCloud sync for cross-device state
- Audio-based rep detection (via microphone, pitch + onset detection)
- Scale/arpeggio warm-up generation (needs piece's key)
- Smart session recommendations based on available time
- Whole-piece practice mode (distinct from individual segments)
- Export of practice data
- Multiple pieces per session rotation (for simultaneous repertoire)
- iPhone companion (for on-the-go review only, not practice)
- Apple Watch companion (for tap-to-log during drill)

---

## 3. Technical Stack

- **Platform:** iPadOS 17.0 minimum
- **Language:** Swift 5.9+
- **UI framework:** SwiftUI
- **PDF rendering:** PDFKit (system framework)
- **OCR:** Vision framework (`VNRecognizeTextRequest`)
- **Audio (metronome):** AVFoundation (`AVAudioEngine` or `AVAudioPlayer` with a click sample)
- **State management:** `@Observable` macro (iOS 17+)
- **Persistence:** `Codable` models, JSON file in Documents directory
- **No third-party dependencies** for v1

### 3.1 Why these choices

- `@Observable` over `ObservableObject`: better granularity for reactive updates, avoids unnecessary re-renders during rapid state changes (drawing rectangles, drill tapping).
- PDFKit over custom rendering: PDFKit handles PDF display, scrolling, zooming, pagination natively. No need to reinvent.
- Vision framework over Core ML: tempo and bar-number OCR don't require custom models. Vision's `VNRecognizeTextRequest` is pre-trained, on-device, fast, and handles this use case directly.
- JSON over SwiftData/CoreData: single-user, single-device, small dataset. JSON is simpler, debuggable with any text editor, version-controllable if desired.
- No third-party deps: reduces attack surface, simplifies builds, avoids version churn. Every feature in v1 can be built with system frameworks.

### 3.2 File structure recommendation

```
PianoPracticeLog/
  App/
    PianoPracticeLogApp.swift
    ContentView.swift
  Models/
    Piece.swift
    Segment.swift
    Session.swift
    Attempt.swift
    EditorState.swift  (or similar state holder)
  Views/
    Library/
      LibraryView.swift
      PieceCardView.swift
    PieceDetail/
      PieceDetailView.swift
      PDFReaderView.swift
      SegmentsPanelView.swift
      SegmentRowView.swift
    Drill/
      DrillView.swift
      RepModeOverlay.swift
      TimeModeOverlay.swift
    SegmentDetail/
      SegmentDetailSheet.swift
    Progress/
      ProgressView.swift
      SegmentProgressChart.swift
  Services/
    PersistenceService.swift
    MetronomeService.swift
    OCRService.swift
    RecommendationEngine.swift
  Utilities/
    GeometricSort.swift
    BarNumberExtractor.swift
```

This is a suggestion. Claude Code can deviate if there's a cleaner structure.

---

## 4. Data Model

All models are value types (structs) where practical. IDs are `UUID`. All models are `Codable` and `Hashable`.

### 4.1 Piece

```swift
struct Piece: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var composer: String?
    var pdfFilename: String  // filename in app Documents; PDF itself stored separately
    var targetTempo: Int?  // piece-level target, used as default for new segments; nil if not set
    var createdAt: Date
    var lastPracticedAt: Date?

    // OCR results (populated async after import)
    var detectedTempo: Int?  // from tempo OCR; user may accept or dismiss
    var detectedTempoAccepted: Bool = false
    var barNumberMap: [BarNumberMapEntry] = []  // from bar-number OCR

    // Segments are stored separately, referenced by pieceId
}

struct BarNumberMapEntry: Codable, Hashable {
    var pageIndex: Int
    var barNumber: Int
    var position: CGPoint  // in PDF page coordinate space
}
```

### 4.2 Segment

```swift
enum SegmentKind: String, Codable {
    case atomic   // a primary, user-drawn segment
    case merged   // a combination of other segments
}

enum SegmentStatus: String, Codable {
    case active       // in rotation, actively working toward target
    case maintenance  // at target, practiced occasionally
    case archived     // out of rotation, but not deleted
}

enum DrillMode: String, Codable {
    case rep
    case time
}

struct Segment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var pieceId: UUID
    var kind: SegmentKind
    var bounds: [SegmentBounds]  // at least 1; can be >1 for multi-region
    var childSegmentIds: [UUID]?  // populated if kind == .merged

    var name: String
    var targetTempo: Int  // the tempo you're currently working toward
    var finalTargetTempo: Int?  // optional long-term target, usually the piece's marked tempo
    var currentTempo: Int  // where you're actually practicing

    var defaultDrillMode: DrillMode
    var repModeTargetReps: Int = 5
    var timeModeDurationSeconds: Int = 60

    var status: SegmentStatus = .active
    var createdAt: Date
    var lastPracticedAt: Date?
}

struct SegmentBounds: Codable, Hashable {
    var pageIndex: Int
    var rect: CGRect  // in PDF page coordinate space (bottom-left origin)
}
```

### 4.3 Session

```swift
struct Session: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var startedAt: Date
    var endedAt: Date?
    var pieceIds: [UUID]  // which pieces were practiced in this session
    var attemptIds: [UUID]  // all attempts made during this session
    var durationSeconds: Int?  // computed from startedAt and endedAt
}
```

### 4.4 Attempt

An "attempt" is a single drill of a segment. It might contain multiple reps (rep mode) or be a single time-boxed effort (time mode).

```swift
enum AttemptResult: String, Codable {
    // Rep mode results (one per rep, stored in repResults below)
    case clean
    case rough

    // Time mode result (single value for the attempt)
    case solid
    case mixed
    case roughOverall  // different name to avoid conflict with rep-mode rough
}

struct Attempt: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var segmentId: UUID
    var sessionId: UUID
    var startedAt: Date
    var mode: DrillMode
    var tempo: Int  // BPM at which the drill was performed

    // Rep mode fields (nil if mode == .time)
    var repResults: [AttemptResult]?  // e.g., [.clean, .clean, .rough, .clean, .clean]
    var consecutiveCleanCount: Int?  // max consecutive cleans in the attempt

    // Time mode fields (nil if mode == .rep)
    var durationSeconds: Int?
    var overallResult: AttemptResult?  // .solid, .mixed, or .roughOverall

    var notes: String?  // optional user-entered notes
}
```

### 4.5 AppState (top-level observable state)

```swift
import Observation

@Observable
final class AppState {
    var pieces: [Piece] = []
    var segments: [Segment] = []
    var sessions: [Session] = []
    var attempts: [Attempt] = []

    // Session state (not persisted — transient)
    var currentSession: Session?
    var currentDrill: DrillState?

    // UI state (not persisted)
    var selectedPieceId: UUID?
    var segmentationModeActive: Bool = false

    init() {
        load()
    }
}

struct DrillState {
    var segmentId: UUID
    var mode: DrillMode  // may differ from segment default (per-drill override)
    var tempo: Int  // may be adjusted before drilling
    var startedAt: Date
    var pendingRepResults: [AttemptResult] = []  // for rep mode, as user taps
    var pendingTimeModeResult: AttemptResult? = nil  // for time mode, set at end
    var remainingSeconds: Int?  // for time mode countdown
}
```

### 4.6 Persisted structure

The JSON file persists everything except session state (`currentSession`, `currentDrill`) and UI state.

```swift
struct PersistedData: Codable {
    var version: Int = 1
    var pieces: [Piece]
    var segments: [Segment]
    var sessions: [Session]
    var attempts: [Attempt]
}
```

On load, `AppState` is hydrated from this structure. On save, this structure is written back.

PDFs themselves are stored as files in the Documents directory, referenced by filename from `Piece.pdfFilename`.

---

## 5. Geometric Sorting

### 5.1 The sort algorithm

Segments within a piece are displayed in musical reading order, derived from geometric position of their bounds.

For atomic segments: use the single `bounds[0]` entry.

For multi-region segments: use the first bounds entry in reading order (top-left-most on earliest page).

For merged segments: use the first child's first bounds entry (recursively).

### 5.2 Sort function

```swift
func sortSegmentsMusically(_ segments: [Segment], allSegments: [Segment]) -> [Segment] {
    segments.sorted { a, b in
        let aFirst = firstBounds(of: a, allSegments: allSegments)
        let bFirst = firstBounds(of: b, allSegments: allSegments)
        return readingOrder(aFirst, bFirst)
    }
}

func firstBounds(of segment: Segment, allSegments: [Segment]) -> SegmentBounds {
    switch segment.kind {
    case .atomic:
        return segment.bounds.sorted(by: boundsReadingOrder).first!
    case .merged:
        guard let childIds = segment.childSegmentIds,
              let firstChild = childIds.compactMap({ id in
                  allSegments.first(where: { $0.id == id })
              }).sorted(by: { sortSegmentsMusically([$0, $1], allSegments: allSegments).first == $0 }).first else {
            return segment.bounds.first!  // fallback
        }
        return firstBounds(of: firstChild, allSegments: allSegments)
    }
}

func boundsReadingOrder(_ a: SegmentBounds, _ b: SegmentBounds) -> Bool {
    readingOrder(a, b)
}

func readingOrder(_ a: SegmentBounds, _ b: SegmentBounds) -> Bool {
    // Page comes first
    if a.pageIndex != b.pageIndex {
        return a.pageIndex < b.pageIndex
    }

    // Same page: check system membership
    if inSameSystem(a.rect, b.rect) {
        // Left-to-right within system
        return a.rect.minX < b.rect.minX
    }

    // Different systems on same page: top-to-bottom by midpoint
    return a.rect.midY < b.rect.midY
}

func inSameSystem(_ a: CGRect, _ b: CGRect) -> Bool {
    let overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
    let smallerHeight = min(a.height, b.height)
    return overlap > smallerHeight * 0.5
}
```

### 5.3 Edge cases and notes

**PDF coordinate space is bottom-left origin.** PDFKit uses PDF-standard coordinates where y increases upward. The sort function above assumes this. If rects are stored in UIKit-style (top-left origin), adjust accordingly.

**Grand staff systems** (treble + bass together, one visual "system" for piano): if the user draws a rectangle that only covers the treble staff of a grand staff, and another that covers only the bass staff of the same grand staff system, these will sort as separate systems even though they're musically simultaneous. For v1, accept this; users are expected to draw rectangles spanning both staves of a grand staff.

**Segments with multiple bounds on different pages:** sort by the earliest (lowest pageIndex) bounds. A multi-region segment spanning pages 1 and 2 sorts by its page-1 bounds.

**Instant re-sort on change:** any mutation to `segments` triggers re-derivation of the sorted list via SwiftUI reactivity. Do not store sort order. The list view reads `sortedSegments` as a computed property.

---

## 6. Recommendation Engine

### 6.1 Purpose

Given the history of sessions and attempts, recommend what the user should practice in today's session. The engine produces an ordered list of segments with suggested tempos and drill modes.

### 6.2 Core rules

**Rule 1: Initial tempo for new segments.**
A segment with no attempts starts at `targetTempo`, which defaults to 50% of `finalTargetTempo` (or the piece's target tempo) at creation time. User can override.

**Rule 2: Tempo progression after a drill.**
Given the attempt just completed:

- Rep mode: compute clean-rate = `(count of .clean results) / (total reps)`
- Time mode: map overall result to a pseudo clean-rate (.solid = 0.9, .mixed = 0.7, .roughOverall = 0.3)

Then:

- clean-rate >= 0.8 → bump `currentTempo` by 5 BPM (capped at `finalTargetTempo`)
- 0.6 <= clean-rate < 0.8 → hold `currentTempo`
- clean-rate < 0.6 → reduce `currentTempo` by 5 BPM (floored at 40 BPM or 30% of target, whichever is higher)

**Rule 3: "Done at target" detection.**
A segment transitions to `.maintenance` status when:

- `currentTempo >= finalTargetTempo` (or piece target)
- AND the last 3 sessions that included this segment all had clean-rate ≥ 0.8 at target tempo

The 3-session requirement uses distinct session IDs, not just 3 attempts. Prevents single-day fluke from marking done.

**Rule 4: Maintenance practice.**
Segments in `.maintenance` status are practiced less frequently. They appear in recommendations with reduced priority (see Rule 6). If a maintenance segment's attempt comes back rough (clean-rate < 0.6), it returns to `.active` status.

**Rule 5: Session priority scoring.**
For each segment, compute a priority score:

```
priority = daysSinceLastPractice × distanceFromTargetTempo × statusMultiplier
```

Where:

- `daysSinceLastPractice` = days since `lastPracticedAt` (capped at 14 to prevent unbounded growth; 1 if never practiced)
- `distanceFromTargetTempo` = `max(1, finalTargetTempo - currentTempo) / 10` (so a segment 50 BPM below target has 5x the priority of one 10 BPM below)
- `statusMultiplier` = 1.0 for `.active`, 0.3 for `.maintenance`, 0.0 for `.archived`

New segments (never practiced) get a priority boost to ensure they enter rotation.

**Rule 6: Session composition.**
A recommended session consists of:

1. One warm-up segment: the first segment in reading order for the piece being practiced, at a comfortable tempo (85-90% of its current working tempo)
2. 3-5 "push" segments: top-priority active segments, in priority order
3. Optionally: 1-2 maintenance segments if time allows
4. Optionally: a whole-piece run suggestion if ≥80% of segments are at target tempo

For v1, output is a flat ordered list: warm-up first, then push segments in priority order. User works through in order, can skip/reorder.

**Rule 7: Whole-piece run suggestion.**
If ≥80% of active segments are at ≥90% of their final target tempo, include a "play through the whole piece" suggestion in the session. This is not a drill — just a checkbox in the session view that the user can tick after completing.

### 6.3 Implementation notes

The engine is a pure function of state. Given `AppState`, it returns a recommended session. No side effects.

```swift
struct SessionRecommendation {
    var warmUpSegmentId: UUID?
    var pushSegmentIds: [UUID]
    var maintenanceSegmentIds: [UUID]
    var suggestWholePieceRun: Bool
}

func recommendSession(for pieceId: UUID, state: AppState) -> SessionRecommendation {
    // ...
}
```

The engine is called when the user taps "Start session" on a piece. The result is displayed for user review before the drill begins.

### 6.4 User override

At any point during a session, the user can:

- Skip a recommended segment
- Drill a segment not in the recommendation
- End the session early
- Change the tempo before starting a drill

The engine doesn't "lock in" the session. Recommendations are suggestions.

---

## 7. User Flows

### 7.1 First launch

On first launch, `AppState.init()` finds no persisted data. Library view opens with an empty state: "No pieces yet. Add your first piece to get started." A large "Add piece" button is prominent.

No tutorial, no onboarding flow.

### 7.2 Adding a new piece

**Trigger:** User taps "Add piece" from the library.

1. iOS document picker opens, filtered to PDFs.
2. User selects a PDF file.
3. The PDF is copied to the app's Documents directory under a UUID filename. The app does not retain a reference to the original file outside its sandbox.
4. Import card appears:
   - Thumbnail of the PDF's first page (rendered at small size)
   - Piece name field, pre-filled with the filename (cleaned up: underscores replaced with spaces, extension removed, non-ASCII handled reasonably)
   - Composer field, empty by default with placeholder "Composer (optional)"
   - "Open piece" button (primary)
   - "Cancel" button (secondary)
5. User edits name if desired, optionally enters composer, taps "Open piece".
6. `Piece` record is created and saved. User is navigated to the piece detail view.
7. In the background (on a concurrent queue):
   - Tempo OCR runs on the first page
   - Bar-number OCR runs on all pages
   - Results populate `Piece.detectedTempo` and `Piece.barNumberMap` when complete
   - Results are presented non-blockingly via banners (see 7.3)

Time from tap to navigation to piece view: ≤ 3 seconds (dominated by the file copy).

### 7.3 Piece detail view — first visit

User has just imported a piece and landed on the piece detail view.

Layout:

- Top bar: back button (to library), piece name (editable by tap), menu button (rename, edit composer, delete piece)
- Main area (left portion, ~70% of width): PDF reader
- Side panel (right portion, ~30% of width): segments panel

The segments panel is empty. A large affordance in the center area: "Create your first segment" with a gentle explanation ("Draw a rectangle around a passage you want to practice").

If tempo OCR completed and detected a tempo: a dismissible banner at the top of the segments panel:

> "Detected tempo: 76 BPM. Use as the piece's target?"
> [Use] [Dismiss]

Tapping "Use" sets `Piece.targetTempo` and `detectedTempoAccepted = true`; banner disappears. Tapping "Dismiss" hides the banner and sets `detectedTempoAccepted = false` (so it doesn't reappear). The detected value remains on the piece for reference.

If bar-number OCR completed: silent, no banner. The `barNumberMap` is just available for use during segment naming.

### 7.4 Creating segments (bulk mode)

**Trigger:** User taps "Create segments" button (visible in the toolbar or at the top of the segments panel).

1. App enters segmentation mode. UI changes:
   - A mode indicator at the top: "Drawing segments — tap Done when finished"
   - "Create segments" button transforms into a prominent "Done" button
   - Cursor on PDF changes to crosshair (if hover supported) or shows a hint
2. User draws a rectangle on the PDF by dragging from one corner to another.
3. On release:
   - A segment is created (atomic, single bounds)
   - Name is auto-generated:
     - If bar numbers are detected within or near the bounds: "Bars X-Y"
     - Else: "Page N segment" (where N is the page index + 1)
   - Target tempo inherited from `Piece.targetTempo` (or 50% of it if set; or 60 BPM placeholder if piece has no target)
   - Default drill mode: `.rep`
4. Rectangle appears on the PDF with highlight color. Segment is added to the panel in its sorted position.
5. A toast appears briefly (1.5 seconds, fades out):
   - Name: "Bars 47-52"
   - Small button: "+ Add region"
   - Small button: "Undo"
6. User can:
   - Draw another rectangle (creates new atomic segment)
   - Tap "+ Add region" on the toast (next rectangle extends this segment)
   - Tap "Undo" (removes this segment)
   - Continue indefinitely
7. Tap "Done" to exit segmentation mode.

**Extending a segment (multi-region):**

- If user taps "+ Add region" on the toast: the toast persists with "Drawing region 2 for Bars 47-52"
- Next rectangle drawn is added to the existing segment's `bounds` array, not as a new segment
- After extending, toast updates: "Bars 47-54 (2 regions) • [+ Add another] [Done]"
- User can keep extending or tap Done to finish this segment
- If another rectangle is drawn without interacting with the toast, it creates a new atomic segment (toast dismisses)

**During segmentation mode:**

- PDF scrolling: two-finger drag
- PDF zoom: pinch
- Segment drawing: one-finger drag
- Tap on existing rectangle: no action (cannot edit during drawing)
- Tap on empty area of PDF outside any rectangle: does nothing

### 7.5 Reviewing and editing segments

Tapping a segment (either on the PDF or in the side panel) brings up the segment detail sheet.

Sheet slides up from bottom, covering ~60% of screen. PDF view is visible but dimmed behind.

Sheet contents:

- Segment name (editable text field)
- Bar range display (if available from bar-number OCR): read-only, e.g., "Bars 47-52"
- Target tempo (stepper: 40-240 BPM)
- Current tempo (read-only, updated by engine)
- Final target tempo (optional; if nil, uses piece's target)
- Drill mode toggle: rep / time
  - If rep: target consecutive reps (stepper: 3-10, default 5)
  - If time: drill duration (stepper: 15s-180s, default 60s)
- Regions list (if multi-region): "Region 1 (Page 2)", "Region 2 (Page 3)" — tap to scroll PDF to that region
- "Add another region" button — re-enters segmentation mode for this specific segment
- Attempt history: compact chart (see 8.5)
- "Merge with next" button (if an adjacent atomic segment exists)
- "Delete segment" button (destructive, with confirmation)

Sheet dismisses by swiping down or tapping outside.

### 7.6 Merging segments

Available from the segment detail sheet via "Merge with next" button, which appears when:

- Current segment is atomic
- The next segment in reading order is atomic
- Neither is part of an existing merged segment

On tap:

1. Confirmation: "Merge 'Bars 47-52' and 'Bars 53-58' into one segment?"
2. User confirms:
   - A new segment with `kind = .merged` is created
   - `childSegmentIds` = [segment1.id, segment2.id]
   - Name defaults to combined: "Bars 47-58"
   - Target tempo: 80% of the lower of the two children's current tempos (transitions are harder)
   - Current tempo: same as target initially
   - Drill mode: inherits from first child
   - Children remain in the segments list but are shown as subordinate to the merged segment

**Display of merged segments in the panel:**

- Merged segment appears at the position of its first child
- Below it, indented: the child segments, slightly dimmed
- Tapping a child still opens its detail sheet (children can still be practiced individually)
- Tapping the merged segment opens its own detail sheet

**Unmerging:**

- Merged segment's detail sheet has "Unmerge" button
- On confirm: the merged segment is deleted; children remain unchanged

### 7.7 Starting a practice session

**Trigger:** User taps "Practice" button in the piece detail view.

1. The recommendation engine runs for this piece.
2. A session recommendation view appears (can be a modal sheet or a new screen):
   - Heading: "Today's session"
   - List of recommended segments in order:
     - "Warm-up: Bars 1-8 at 65 BPM" (warm-up card, visually distinct)
     - "Bars 47-52 at 85 BPM (was 80 yesterday, 4/5 clean)"
     - "Bars 53-58 at 70 BPM (new)"
     - "Bars 21-28 at 95 BPM (maintenance)"
   - (If applicable) "Optional: play through the whole piece at 90 BPM"
   - "Start" button (primary)
   - "Modify" button (secondary) — lets user reorder/remove segments, add others
3. User taps "Start". A new `Session` record is created with `startedAt = now`.
4. First segment's drill screen opens.

### 7.8 Drill screen

See Section 8 for detailed drill screen specification.

### 7.9 Ending a session

Session ends when:

- User taps "End session" (from drill screen's menu)
- User completes all recommended segments and taps "Finish session"

On end:

- `Session.endedAt = now`
- Session summary view appears briefly (3-5 seconds, auto-dismisses or manual dismiss):
  - "Session complete"
  - Duration
  - Segments practiced
  - Highlights: "Seg 3 bumped to 90 BPM", "Seg 5 marked done"
- User returns to piece detail view

### 7.10 Returning to a piece later

When user returns to a piece from the library:

1. Piece detail view opens, same layout as before
2. Segments panel shows existing segments with their current state (tempos, status)
3. Any segments marked as "due for practice today" are indicated (subtle badge or color)
4. "Practice" button prominent, ready for tap

Second-session flow: tap piece → tap "Practice" → see recommendations → tap "Start" → drill. Three to four taps to playing.

---

## 8. Screen Specifications

### 8.1 Library view

**Purpose:** List of all pieces. Entry point to piece management and practice.

**Layout (iPad landscape):**

```
+--------------------------------------------------------------+
|  Piano Practice                          [Progress] [Settings]|
+--------------------------------------------------------------+
|                                                              |
|  [Piece card]  [Piece card]  [Piece card]  [Piece card]      |
|                                                              |
|  [Piece card]  [Piece card]  [Piece card]  [+ Add piece]     |
|                                                              |
+--------------------------------------------------------------+
```

**Components:**

**Header bar:**

- Title: "Piano Practice"
- Right side: "Progress" button (navigates to global progress view), "Settings" button (minimal — just "About" and "Reset data" for v1)

**Piece cards (grid):**

- 4 columns in landscape (adjust for screen size)
- Each card:
  - Thumbnail of first page (rendered from PDF)
  - Piece name (one line, truncate with ellipsis)
  - Composer (smaller, secondary color, one line)
  - Status footer: small text like "12 segments • last practiced 2 days ago" or "New — not yet practiced"
  - Due indicator: subtle badge if any segments are due for practice ("●" dot in corner)
- Tap: navigates to piece detail view
- Long-press: context menu with "Rename", "Delete"

**Add piece card:**

- Distinct from piece cards (dashed border, "+" icon, "Add piece" label)
- Tap: triggers the add-piece flow (section 7.2)

**Empty state:**

- When no pieces: large centered illustration area with "Add your first piece to get started" and a prominent "Add piece" button

### 8.2 Piece detail view

**Purpose:** View PDF, define segments, review segments, launch practice session.

**Layout (iPad landscape):**

```
+--------------------------------------------------------------+
|  [<]  Bars 47-52 (editable)              [Practice] [menu]  |
+--------------------------------------------------------------+
|                                                              |
|   [ PDF Reader            ]   [ Segments Panel             ]|
|   [ (scrollable,          ]   [ ─────────────────          ]|
|   [  zoomable,            ]   [ Bars 1-8            ●     ]|
|   [  shows highlighted    ]   [ Bars 9-16                  ]|
|   [  rectangles)          ]   [ Bars 17-20                 ]|
|   [                       ]   [ Bars 47-52   working: 85  ]|
|   [                       ]   [ Bars 53-58                 ]|
|   [                       ]   [ [+ Create segments]         ]|
+--------------------------------------------------------------+
```

**Components:**

**Header:**

- Back button (to library)
- Piece name (tap to edit inline)
- "Practice" button — starts a session (section 7.7). Disabled if no segments exist.
- Menu button (overflow): Rename piece, Edit composer, Delete piece, Edit piece target tempo

**PDF Reader (left 70% of main area):**

- Uses PDFKit's `PDFView` wrapped in a SwiftUI representable
- Continuous vertical scroll through pages
- Pinch to zoom, two-finger drag to pan
- Existing segment rectangles drawn as overlays
- Each rectangle highlighted in a color indicating status:
  - Active: default blue, semi-transparent fill
  - Maintenance: green, semi-transparent fill
  - Archived: grey, minimal visibility
- Tapping a rectangle opens the segment detail sheet
- In segmentation mode: one-finger drag creates new rectangle

**Segments Panel (right 30% of main area):**

- Vertically scrollable list of segments in musical order
- Each row:
  - Name (e.g., "Bars 47-52")
  - Current tempo (e.g., "85 BPM")
  - Status indicator (small colored dot: active/maintenance/archived)
  - "Due" badge if segment has been flagged by engine as priority
  - Tap: opens segment detail sheet
  - Row is the "primary affordance"; tapping it anywhere opens details
- For merged segments: displayed as a row with a disclosure chevron; children displayed indented below when expanded
- Bottom of panel: "+ Create segments" button (enters segmentation mode)

**Tempo OCR banner (top of segments panel, when applicable):**

- Appears if `detectedTempo != nil` and `detectedTempoAccepted == false` and user has not dismissed
- "Detected tempo: 76 BPM. Use as target?"
- Two buttons: "Use", "Dismiss"
- Single-line, subtle background, minimally intrusive

**Segmentation mode overlay:**

- Appears as a banner at the top when `segmentationModeActive == true`
- "Drawing segments — tap Done when finished"
- Prominent "Done" button
- Extension toast appears briefly after each rectangle drawn (see 7.4)

### 8.3 Drill screen (the core of the app)

**Purpose:** Support practice of a single segment. User plays piano, looks at PDF, logs reps or time.

**Design principle:** This screen is used during the playing state. All UI decisions should minimize cognitive load.

**Layout (full screen, iPad landscape):**

```
+--------------------------------------------------------------+
| [End session]                              [Mode: rep ▾]     |
+--------------------------------------------------------------+
|                                                              |
|           [ PDF page with segment highlighted,               |
|             auto-zoomed and centered on the segment's        |
|             first bounds. Other content dimmed. ]            |
|                                                              |
|                                                              |
+--------------------------------------------------------------+
|                                                              |
|  Bars 47-52   ♩ = 85                      [0/5 clean reps]   |
|  [Rough]                                            [Clean]  |
|                                                              |
+--------------------------------------------------------------+
```

**Components:**

**Top bar:**

- "End session" button (left): confirms before ending; saves session, returns to piece view
- Mode indicator / selector (right): current drill mode, tappable to switch for this drill only (doesn't change segment default)
- Minimal — no piece name, no segment name here (those are shown in the lower bar)

**PDF display (main area, ~75% of vertical space):**

- Shows the PDF page that contains the segment's first bounds
- Auto-zoomed and centered on the segment's rect (with ~20% padding around)
- Highlighted rectangle over the segment's bounds
- User can pinch-zoom or two-finger-pan to adjust view manually (useful if they want to see more context)
- Double-tap: resets zoom to auto-fit segment
- For multi-region segments: show the first bounds by default; a small UI affordance (swipe indicator at edge, or tiny "Region 2 / 2" label) lets user switch views; swipe left/right to navigate between bounds

**Bottom bar (drill controls):**

- Left side:
  - Segment name: "Bars 47-52"
  - Current tempo: "♩ = 85"
- Right side (rep mode):
  - Rep counter: "0/5 clean reps"
  - Two big tap targets:
    - "Rough" (left of the two, muted color)
    - "Clean" (right, accent color, slightly larger)
- Right side (time mode):
  - Countdown timer: "0:45 remaining"
  - Single progress bar showing drill progress
  - No buttons during play; only at end

**Metronome:**

- Audio click at the segment's tempo, starts automatically when drill screen opens
- Visual indicator: small dot or pulse on the time signature / tempo area, flashes with each beat
- No visible metronome controls during drill (tempo is fixed for the drill); adjust before starting

**Rep mode interaction (the common case):**

1. User reads segment, plays through
2. After the rep, taps "Clean" or "Rough"
3. Counter updates:
   - Clean: "1/5 clean reps"
   - Rough: counter resets to "0/5 (last rep was rough)"
4. User plays again
5. When counter reaches target reps consecutively clean (default 5):
   - Brief celebration: subtle haptic (if supported), visual flash of counter
   - Prompt: "5 clean in a row! Next step?"
     - Options: "Bump to 90 BPM next time" (primary), "Hold at 85", "I'm done with this segment for today"
6. User taps option; drill ends; `Attempt` is saved; drill view transitions to next segment in session

**Time mode interaction:**

1. User taps "Start drill" (the bottom bar shows this button if time mode and not yet started)
2. Countdown begins; metronome plays; user drills freely
3. When time expires:
   - Soft chime
   - Three big buttons: "Solid", "Mixed", "Rough"
   - User taps one
4. `Attempt` is saved; drill view transitions

**Aborting a drill:**

- User can swipe down from top or tap "End session" to abort mid-drill
- Confirmation: "End this drill? Current attempt will not be saved."
- Options: "Save and continue" (save attempt as-is, move to next), "Abort" (don't save, exit to piece view), "Cancel" (return to drill)

**Transition between drills in a session:**

- After saving an attempt, drill view fades briefly (500ms) and loads next segment
- Tempo, segment name, PDF view update
- Metronome auto-starts at new tempo
- No "Are you ready?" dialog — just continuous flow

**Option to change tempo before starting a drill:**

- Before the user has started making reps or the timer (in time mode) has begun, a "tempo" control is editable: small +/- buttons or tap to enter numeric value
- Once drill has started (first rep logged, or timer running), tempo is locked
- Changing tempo here uses this value for the drill only; doesn't change `Segment.currentTempo`

### 8.4 Segment detail sheet

**Purpose:** View and edit segment properties; see attempt history.

**Layout (bottom sheet, ~60% of screen height):**

```
+--------------------------------------------------------------+
|                                                       [x]    |
|  Bars 47-52 (editable)                                        |
|  Regions: Page 2, Page 2 (2 regions)                          |
|                                                              |
|  Target tempo      [85]  BPM    Final target  [120]  BPM     |
|  Current tempo     85 BPM (auto-updated by engine)           |
|                                                              |
|  Drill mode        (•) Rep      ( ) Time                     |
|  Target reps       [5]                                       |
|                                                              |
|  [Add another region]    [Merge with next]    [Delete]       |
|                                                              |
|  History:  [chart showing tempo over time]                   |
|            Last 10 attempts:  [compact table]                |
+--------------------------------------------------------------+
```

**Components:**

**Header:**

- Segment name (tap to edit, inline)
- Bar range (read-only, from OCR)
- Close button (X)

**Tempo controls:**

- Target tempo: stepper, 40-240 BPM
- Final target tempo: stepper, optional; if nil, uses piece target
- Current tempo: read-only, with tooltip explaining it's auto-updated

**Drill mode:**

- Radio-style toggle: Rep or Time
- Below: appropriate settings
  - Rep mode: "Target consecutive reps" stepper, 3-10
  - Time mode: "Drill duration" stepper, 15s-180s in 15s increments

**Regions:**

- If multi-region: list of each region with "Page N" and small thumbnail
- Tap a region: scrolls PDF to show that region (sheet stays open)
- "Add another region" button: closes sheet, enters segmentation mode targeted at this segment

**Merge:**

- "Merge with next" button: opens confirmation (section 7.6)
- Only shown if conditions met

**Delete:**

- Red-outlined "Delete segment" button
- Confirmation: "Delete 'Bars 47-52'? This cannot be undone."

**History:**

- Small line chart: working tempo over time (one data point per session)
- Below chart: table of last 10 attempts with columns: date, mode, tempo, result summary
- Tap a row: expanded view of that specific attempt (minor feature, v1 can omit)

### 8.5 Progress view (global)

**Purpose:** Overview of progress across all pieces and recent practice activity.

**Layout (full screen):**

```
+--------------------------------------------------------------+
|  [<] Progress                                                |
+--------------------------------------------------------------+
|                                                              |
|  Practice calendar (last 30 days)                            |
|  [ heatmap-style grid showing days with sessions ]           |
|                                                              |
|  Active pieces:                                              |
|  ┌──────────────────────────────────────────────┐            |
|  │ Nod-Krai                           70% ready │            |
|  │ 8 / 12 segments at target                    │            |
|  └──────────────────────────────────────────────┘            |
|                                                              |
|  ┌──────────────────────────────────────────────┐            |
|  │ Chopin Etude Op. 10 No. 4          30% ready │            |
|  └──────────────────────────────────────────────┘            |
|                                                              |
|  Recent sessions                                             |
|  Jan 15 • 38 min • 6 segments worked                         |
|  Jan 14 • 22 min • 4 segments worked                         |
|  Jan 12 • 45 min • 8 segments worked                         |
+--------------------------------------------------------------+
```

**Components:**

**Practice calendar:**

- 30-day grid, one cell per day
- Empty cells: no practice
- Filled cells: color intensity proportional to session duration (or just binary)
- Tap a cell: shows that day's sessions below

**Per-piece progress cards:**

- One per piece
- Piece name
- Readiness percentage: (segments at target / total active segments) × 100%
- "X of Y segments at target"
- Tap: navigates to that piece's detail view

**Recent sessions list:**

- Last 10 sessions, reverse chronological
- Each: date, duration, count of segments practiced
- Tap a row: session detail view (v1 can be minimal: list of attempts in that session)

### 8.6 Settings (minimal)

For v1, a single settings screen accessible from library header.

**Contents:**

- App version
- "About" (just the app name and a brief description)
- "Reset all data" (destructive, wipes all pieces, segments, sessions; confirmation required)
- Nothing else

No user preferences in v1. No account. No theme selection.

---

## 9. OCR Implementation (Experimental)

### 9.1 Principle

Both OCR features are experimental and must degrade gracefully. The app is fully usable without them. Their outputs are suggestions, never defaults that lock in behavior without user confirmation.

### 9.2 Tempo OCR

**Trigger:** Called as a background task immediately after PDF import.

**Process:**

1. Render the first page of the PDF to a UIImage at ~2x scale (for better OCR accuracy).
2. Crop to the top 15% of the image (tempo marks almost always appear there, often above the first system).
3. Create a `VNRecognizeTextRequest`:
   - `recognitionLevel = .accurate`
   - `usesLanguageCorrection = false` (tempo marks aren't prose; don't let the model "correct" "Lento" into "Lent")
4. Perform the request.
5. From the observations, extract candidate strings.
6. Run post-processing to find tempo-relevant patterns:
   - Metronome mark: regex `[=]\s*(\d{2,3})` (matches "= 76", "=120", etc.)
   - Italian tempo terms (whitelist): Largo, Lento, Adagio, Andante, Moderato, Allegretto, Allegro, Vivace, Presto (and their common modifiers: molto, poco, più, meno, assai)
7. If both found: combine (e.g., "Lento ♩ = 76" yields both)
8. Populate `Piece.detectedTempo` with the numeric BPM.
9. Save piece.
10. SwiftUI reactivity shows the banner on the piece detail view.

**Failure modes:**

- No text detected: `detectedTempo` remains nil, no banner shown.
- Text detected but no tempo pattern: same.
- Multiple tempos detected (tempo change mid-piece): use the first one on page 1. Document this limitation.

**Expected latency:** 200-500ms on modern iPads. User should never wait for this.

### 9.3 Bar-number OCR

**Trigger:** Called as a background task after PDF import, after tempo OCR completes.

**Process:**

1. For each page of the PDF:
   - Render to UIImage at 2x scale
   - Run `VNRecognizeTextRequest` on the full page
2. For each detected text observation:
   - Filter to numeric strings only
   - Filter to small text (bar numbers are typically smaller than body text; use bounding box height as heuristic)
   - Filter to numbers in reasonable range (1-300 for most pieces)
3. Bar numbers in engraved scores typically appear:
   - At the start of each system (left edge)
   - Above the top staff of that system
   - So filter observations by horizontal position (left 20% of page) and cluster by system
4. For each matching observation:
   - Extract the number
   - Record its position (bounding box center, in PDF coordinates)
   - Create a `BarNumberMapEntry`
5. Populate `Piece.barNumberMap`.

**Use during segmentation:**

When a new segment rectangle is drawn:

1. Look up all `BarNumberMapEntry` entries on the same page whose positions fall within (or near) the rectangle's bounds. Use a margin of ~20 points around the rectangle.
2. If 1+ entries found:
   - Min bar number: earliest bar number in the set
   - Max bar number: latest bar number
   - Name = "Bars {min}-{max}"
3. If 0 entries found: fall back to "Page {N} segment" naming.

**Expected accuracy:**

- Clean engraved scores: 90%+ of bar numbers detected correctly
- Poor scans: lower; may need user manual override

**Failure modes:**

- Some bar numbers missed: no problem, just means those specific segments get fallback names
- False positives (non-bar numbers recognized): bounding box filtering usually prevents this; if not, user renames manually

### 9.4 When OCR runs

- **On import:** both tempo and bar-number OCR run once, in background, results saved to piece
- **Re-run on demand:** segment detail menu has "Re-run OCR" option (nice-to-have, can skip for v1)
- **Not during drill:** OCR never runs during a practice session; CPU/memory reserved for other work

### 9.5 User-facing language

Keep it subtle. Banners say "detected" not "found" or "identified" (conveys uncertainty). Never use phrases like "our AI" or "smart detection" — this is just text recognition, frame it plainly.

---

## 10. Metronome

### 10.1 Design

A simple click track synced to the drill's tempo. Audio-only (no haptic).

### 10.2 Implementation

Use `AVAudioEngine` with a pre-loaded click sample (include a short WAV file of a woodblock or metronome click, bundled in the app).

```swift
final class MetronomeService {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var clickBuffer: AVAudioPCMBuffer?
    private var tempo: Int = 120
    private var timer: Timer?

    func start(bpm: Int) {
        self.tempo = bpm
        scheduleNextClick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        player.stop()
    }

    private func scheduleNextClick() {
        let interval = 60.0 / Double(tempo)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            self.player.scheduleBuffer(self.clickBuffer!, at: nil, options: .interrupts)
        }
    }
}
```

(This is illustrative; the actual implementation may use `AVAudioEngine`'s sample scheduling for better timing accuracy.)

### 10.3 Timing accuracy

At moderate tempos (60-180 BPM), Timer-based scheduling is adequate. For strict accuracy, use `AVAudioEngine`'s `scheduleBuffer(at:)` with explicit audio frames.

### 10.4 Volume control

No in-app volume control. User adjusts system volume.

### 10.5 Tempo changes

Tempo is fixed for the duration of a drill. Changing tempo stops and restarts the scheduler.

### 10.6 Audio session

Configure `AVAudioSession` with category `.playback` to allow mixing with other audio (in case user has practice accompaniment playing).

---

## 11. Implementation Phases

Each phase produces a running, testable app. Finish a phase completely before moving to the next. Commit after each phase.

### Phase 1: Scaffold (2-3 hours)

- Create iPad-only SwiftUI project, iOS 17.0 minimum
- Lock to landscape orientation
- Implement all data models (Piece, Segment, SegmentBounds, Session, Attempt, enums)
- Implement `AppState` with `@Observable`
- Empty ContentView that instantiates AppState and shows placeholder text

**Deliverable:** Launches with empty state, data model compiles.

### Phase 2: Library view (3 hours)

- Library view with grid layout
- Piece cards (with mock data or empty state initially)
- "Add piece" flow with document picker
- Stub import logic: copy PDF to Documents directory, create Piece record, navigate to detail view

**Deliverable:** Can import a PDF, see it in library, tap to open detail view (which can be placeholder).

### Phase 3: Piece detail view — PDF reader (3-4 hours)

- `PDFView` wrapped for SwiftUI
- Renders the imported PDF
- Supports scrolling, zooming, pagination natively
- Back button to library
- Title with piece name

**Deliverable:** Can open a piece, view its PDF, zoom, scroll between pages.

### Phase 4: Segment creation — single region (4-5 hours)

- Segmentation mode toggle
- Drag-to-draw rectangle gesture on PDF
- Rectangle stored as atomic Segment with single bounds
- Rectangle rendered as overlay on PDF
- Segments panel on the right shows the segment
- Tap existing rectangle: no-op for now (detail sheet comes later)

**Deliverable:** Can create segments by drawing rectangles; they appear on PDF and in panel.

### Phase 5: Geometric sorting (1-2 hours)

- Implement `sortSegmentsMusically`
- Segments panel displays in sorted order
- New segments slot into correct position on creation
- Smooth animation on re-sort (SwiftUI `.animation()`)

**Deliverable:** Segments always appear in musical reading order.

### Phase 6: Segment detail sheet (3-4 hours)

- Tap segment (panel or rectangle) opens bottom sheet
- Sheet shows name, tempos, drill mode, settings
- Edit any field updates underlying segment
- Delete segment functionality (with confirmation)

**Deliverable:** Can edit segment properties; changes persist.

### Phase 7: Persistence (2 hours)

- Codable on all models
- Save/load JSON to Documents directory
- Debounced save on mutations
- App restart: state is preserved

**Deliverable:** Close app, reopen, all state is there.

### Phase 8: Multi-region segments (3-4 hours)

- Toast UI after drawing a rectangle with "+ Add region" button
- Extending a segment adds another rectangle to its bounds array
- PDF rendering shows all bounds of a segment
- Segment detail sheet lists regions
- Sort by first bounds

**Deliverable:** Can create segments spanning multiple rectangles, including across systems/pages.

### Phase 9: Metronome (2-3 hours)

- MetronomeService with start/stop and BPM control
- Click sample bundled with app
- Audio session configured

**Deliverable:** Metronome plays at requested BPM; can be started and stopped.

### Phase 10: Drill screen — rep mode (4-5 hours)

- Drill view with cropped PDF display (centered on segment's first bounds)
- Bottom bar with segment info, tempo, rep counter
- Clean/Rough buttons
- Tap logic: increment counter, reset on rough, detect target reached
- Metronome auto-starts on drill open, stops on drill end
- End-of-drill prompt with tempo-bump options
- Create and save Attempt record on drill completion

**Deliverable:** Can drill a segment in rep mode, log reps, save attempts.

### Phase 11: Drill screen — time mode (3 hours)

- Time mode variant of drill screen
- Countdown timer, progress bar
- End-of-drill three-option assessment (Solid/Mixed/Rough)
- Save attempt with time mode fields

**Deliverable:** Can drill in time mode.

### Phase 12: Session flow (3-4 hours)

- Session recommendation view
- Recommendation engine (Rules 1-6 from Section 6)
- Session flow: warm-up → push segments in order
- Transition between drills (fade, load next)
- End-of-session summary

**Deliverable:** Can start a session, the tool recommends segments, drill through them.

### Phase 13: Recommendation engine — full rules (2-3 hours)

- Tempo progression logic (Rule 2)
- Done-at-target detection (Rule 3)
- Maintenance mode (Rule 4)
- Priority scoring (Rule 5)
- Update segment state after each attempt

**Deliverable:** Segments advance tempo, transition to maintenance, recommendations reflect priority.

### Phase 14: Merge concept (3 hours)

- "Merge with next" in segment detail sheet
- Create merged segment with child references
- Display merged segments in panel with children indented
- Practice merged segments like any other segment
- Unmerge functionality

**Deliverable:** Can merge adjacent segments, practice the merge, unmerge.

### Phase 15: Progress view (2-3 hours)

- Global progress screen
- Practice calendar (heatmap)
- Per-piece readiness cards
- Recent sessions list

**Deliverable:** Can view progress across all pieces and recent sessions.

### Phase 16: OCR — tempo (2-3 hours)

- OCRService with tempo detection
- Runs as background task on import
- Populates `Piece.detectedTempo`
- Banner in piece detail view on success
- User can accept or dismiss

**Deliverable:** Imports show detected tempo when OCR succeeds.

### Phase 17: OCR — bar numbers (3-4 hours)

- Bar-number detection in OCRService
- Runs as background task on import
- Populates `Piece.barNumberMap`
- Used during segment creation for auto-naming

**Deliverable:** New segments get "Bars X-Y" names when OCR succeeds.

### Phase 18: Polish (3-5 hours)

- Dark mode support
- Haptic feedback on key interactions (if supported)
- Fade animations on delete
- Empty state illustrations
- Touch target audit (≥44pt)
- Minor visual refinements

**Deliverable:** App feels polished, not prototype-y.

### Total estimated effort: 45-60 hours

Spread over 4-6 weeks of evening and weekend work.

---

## 12. Explicit Non-Goals

Things tempted to build but deliberately not building:

- ❌ Undo/redo stack
- ❌ Copy/paste of segments
- ❌ Pencil-specific features (pressure, scribble, tool picker)
- ❌ Notification system or reminders
- ❌ Sound effects beyond metronome
- ❌ Animations beyond those specified in Phase 18
- ❌ Custom themes or color customization
- ❌ Fonts beyond system defaults
- ❌ Custom iconography (use SF Symbols exclusively)
- ❌ Multi-user scenarios
- ❌ Syncing between devices
- ❌ Exporting session data
- ❌ Integration with Apple Music, Music Memos, or other apps
- ❌ MIDI keyboard integration
- ❌ Backup/restore UI (user can copy the JSON manually if needed)

If in doubt about a feature: don't add it. v1 is small and focused. Growth happens in v1.1+.

---

## 13. Handoff Notes for Claude Code

### 13.1 Starting point

This project may be grafted onto an existing SwiftUI iPad project. Before writing new code:

1. Audit the existing codebase
2. Identify what's compatible with this spec and what conflicts
3. Propose integration approach to the developer before changing anything
4. Default to adding new code in new files rather than modifying existing files when possible

### 13.2 Working style

- Follow the phases in Section 11 in order
- Each phase should produce a running app, not just code
- Commit after each phase with a meaningful message
- Don't skip phases or merge them; they're scoped to be independently testable
- When a phase is bigger than expected, ask before attempting to reduce scope

### 13.3 When stuck or unclear

For decisions not covered by this spec:

1. Check the mockup if available, or Section 12's non-goals
2. Default to the simpler option
3. Default to iOS platform conventions (SF Symbols, system colors, standard gestures)
4. Ask the developer before making significant architectural choices

### 13.4 Testing

No formal test suite for v1. Manual exploratory testing.

At each phase, verify:

- The phase's deliverable actually works
- Previous phases' deliverables still work (no regressions)
- Edge cases from Section 5.3 (geometric sorting) and 7.4 (segmentation)
- Persistence: force-quit after a change, relaunch, verify state restored

### 13.5 Performance targets

For v1 with realistic data (5-10 pieces, ~100 segments each, ~30 sessions):

- Library view loads in < 1 second
- Piece detail view loads in < 2 seconds
- Drill transitions in < 500ms
- Segment re-sort is imperceptible (< 100ms)

If performance falls below these, profile with Instruments before optimizing.

### 13.6 What to ask about vs. what to decide

Ask the developer about:

- Deviating from this spec
- Adding features not in scope
- Major architectural decisions (e.g., different persistence mechanism)
- Third-party library additions (strongly discouraged)

Decide independently:

- Minor UI refinements within spec guidelines
- Code organization and file structure
- Implementation approach for a feature (multiple valid ways to do it)
- Error message wording, minor UX details

### 13.7 Aesthetic defaults

When in doubt:

- Use `Color.primary`, `Color.secondary`, `Color.accentColor`
- Use system fonts (`.body`, `.headline`, etc.), not custom fonts
- Use SF Symbols for icons (no custom SVGs or image assets except the metronome click sample and app icon)
- Standard iOS corner radii and spacing
- Respect Dark Mode from day one

---

## 14. Acceptance Criteria for v1 Complete

v1 is done when the developer can:

1. Open the app
2. Import a PDF of a piece they want to practice
3. See the tempo and bar numbers detected (if OCR succeeds)
4. Draw rectangles to define practice segments
5. See segments auto-named and auto-ordered
6. Extend a segment to multiple regions across systems
7. Open a segment's detail sheet, edit its properties
8. Start a practice session from the piece view
9. Receive sensible recommendations (warm-up + push segments)
10. Drill a segment in rep mode, logging reps
11. Drill a segment in time mode, logging duration and assessment
12. See tempo progress upward as clean-rate justifies
13. See a segment enter maintenance after sustained mastery
14. Merge two adjacent segments and practice the combined segment
15. View progress across pieces in the global progress view
16. Close the app and reopen — all state preserved

If all of the above works smoothly, v1 ships.

---

_End of specification. This is the complete brief for v1. When implementation begins, work through the phases in Section 11 in order. Resist scope expansion — the value is in shipping v1 and iterating based on real use, not in making v1 perfect._
