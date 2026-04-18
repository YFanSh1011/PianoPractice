# Piano Practice Log — Design Conversation Export

A record of the design conversation that shaped this product. Organized thematically rather than chronologically so related decisions appear together. Preserves reasoning and tradeoffs, not just conclusions.

This document is companion context for coding agents working on the implementation. It explains _why_ the product is shaped the way it is, which helps when making judgment calls during implementation.

The two spec documents (`piano_practice_log_v1_spec.md` and `piano_practice_log_session_revision.md`) contain the authoritative current specifications. This document is background: the thinking that produced those specs.

---

## Table of Contents

1. Product Genesis and Pivot History
2. Core Product Definition
3. The Cognitive-Load Principle
4. PDF-Based Segmentation (The Core Architectural Choice)
5. Geometric Ordering and Sorting
6. Multi-Region Segments
7. Drill Modes (Rep vs Time)
8. The Merge Concept
9. Recommendation Engine and Pedagogy
10. OCR Features (Experimental)
11. Session Model Evolution
12. UI Flow and Default State
13. Rendering and Technical Stack
14. Free Practice and the Minimum Case
15. Scope Discipline and Explicit Cuts
16. Product Philosophy (Free, Personal, Focused)

---

## 1. Product Genesis and Pivot History

The product went through several significant pivots before settling on its current form. This history matters because it explains why certain features are deliberately NOT in the product.

### Starting point

Initial framing: an ambitious AI piano tutor that would handle notation editing, OMR correction, audio analysis, and practice guidance. The tool was imagined as a comprehensive assistant for serious piano students.

### Pivot 1: Narrowed to a notation editor

The first serious narrowing focused on the notation editing layer — specifically, correcting MusicXML output from OMR (optical music recognition). Extensive design work was done on a direct-manipulation editor with:

- Toggle-based toolbar reflecting applied state
- Marquee selection
- Direct manipulation (drag noteheads to change pitch)
- First-class elements (slurs, dynamics, articulations, etc.)
- Multi-page, multi-voice support

A full interactive HTML/SVG mockup was built and iterated over multiple versions.

### Pivot 2: Realization that notation editing is the wrong layer

Several converging observations led to cutting the notation editor entirely:

- OMR quality is perpetually imperfect; correction UX has no perfect solution
- Building a notation editor is a notoriously hard engineering problem (30+ years of research, many failed startups)
- Rendering high-quality notation requires either massive hand-coded logic or WebView-based library integration
- The actual user need was not notation editing but **practicing**

The key realization: if the goal is to help practice, you don't need to understand the notation. You just need to know where on the score the user wants to practice.

### Pivot 3: Practice log as the core product

The current form. The tool is a practice log — a structured tracker for piano practice sessions. It uses PDFs as the reference material but does not parse, understand, or edit the notation.

The analogy that crystallized this: a gym workout tracker. Gym apps don't understand the biomechanics of a squat. They just track sets, reps, weight, and let the user focus on lifting. A piano practice tool can work the same way — track what segments were practiced, at what tempo, with what result, and recommend what to do next.

### Pivot 4: From rep-counting to multi-mode drilling

The first implementation attempt focused on rep counting as the measurement primitive. Real testing revealed a problem: for short segments (1-2 bars playing in 2-3 seconds), tapping a button between every rep creates unacceptable friction. It interrupts the physical flow of repetition practice.

The solution: two drill modes. Rep mode for longer segments where per-rep logging works. Time mode for short segments where you drill for a fixed duration and do one self-assessment at the end.

This matched how serious practice actually happens: short passages get "drill until solid," longer passages get "play it N times cleanly."

---

## 2. Core Product Definition

### What the product is

An iPad-native practice log for piano students. The tool externalizes the decisions and tracking that normally clog working memory during practice.

Users:

1. Import PDFs of pieces they're practicing
2. Draw rectangles on those PDFs to define practice segments
3. Practice those segments with the tool tracking tempo, reps, clean-rate
4. Receive recommendations on what to practice and at what tempo, based on history

### What the product is NOT

Explicitly out of scope:

- Notation editor (doesn't parse or edit music notation)
- OMR tool (doesn't convert PDFs to structured music data)
- MusicXML tool (doesn't import, export, or use MusicXML)
- Audio analyzer (doesn't listen to playing, no pitch detection)
- Music player (doesn't know the notes, can't play them)
- AI tutor (no generative features, no "smart" feedback)

The architectural discipline: treat the PDF as an image. The rectangles are the segments. User-reported taps are the practice data. No musical understanding on the tool's part.

### Target user

One user: the developer. The design target is "does this serve my own practice." Secondary audience: similarly motivated serious piano students who have failed to maintain manual practice systems.

Assumed profile:

- Intermediate-to-advanced student
- Practices daily or near-daily
- Works on specific repertoire, not sight-reading
- Has scores as PDFs (IMSLP, publishers, OMR output, scans)
- Wants structure but has abandoned manual tracking approaches

---

## 3. The Cognitive-Load Principle

This is the most important design principle and shapes many specific decisions.

### The two cognitive states of practice

Piano practice has two distinct cognitive modes:

**Playing state:** High cognitive load. Attention is on hands, notes, rhythm, dynamics, sound quality, and musical interpretation. Almost no capacity for additional tasks.

**Transition state:** Low cognitive load. Between segments, between reps, between sessions. User can interact with tools, make decisions, read information.

### Why this matters for the tool

A naive practice tracker would ask the user to log things during play: note wrong notes, track tempo, count reps. Every such demand competes with the actual practice. Users either stop using the tool or practice less effectively.

**The tool must do all its work during transition states.** Never demand attention during playing.

### Specific applications of this principle

**Pre-configure, then play:** Before a segment starts, the tool sets the metronome tempo, displays the segment, shows what's being worked on. During play, the tool ideally does nothing but keep time. User taps clean/rough between reps (transition state), not during.

**Binary logging over continuous:** Clean/rough is a single binary decision made at a natural pause. A 1-5 scale would require thinking.

**Batch over per-rep for short segments:** This is why time mode exists. For a segment playing in 3 seconds, even clean/rough per rep is too frequent. Better: drill for 60 seconds continuously, one assessment at the end.

**Minimal visual interface during drill:** The drill screen shows just what's needed — segment reference, tempo, counter or timer. No extra chrome.

### Why previous tracking apps failed

The developer's prior flashcard-style practice app failed not because of bad features but because of this cognitive-load issue. Using it required thinking during play. The mental overhead killed adoption.

This insight drove much of the v1 design: minimize in-session interaction to almost nothing.

---

## 4. PDF-Based Segmentation (The Core Architectural Choice)

This is the decision that makes the whole product tractable.

### The problem

How does the tool know what "segment" means? Traditional approaches:

- MusicXML representation (requires parsing, correction, rendering)
- User types bar ranges (tedious, error-prone, assumes bar numbers visible)
- User describes segments in text (imprecise, hard to reference later)

All of these add complexity and friction.

### The PDF-rectangles approach

The user imports a PDF of their score. The tool displays it using iOS's native PDFKit. The user draws rectangles on pages. Each rectangle IS a segment.

The tool doesn't need to know what notes are in the rectangle. It just needs to remember:

- Which PDF page
- What rectangle coordinates
- A user-given name (or auto-generated)
- Associated practice data (tempos, attempts, etc.)

### Why this works so well

**The PDF is the score the user already has.** Every serious student has pieces as PDFs. Using the PDF as the canvas means working with the artifact they already live in.

**Segmentation is direct manipulation.** Draw a rectangle. That's the segment. No translation step.

**No notation parsing required.** Dramatic simplification. No Verovio, no OSMD, no MusicXML, no hand-drawn staves.

**Visual reference is automatic.** When the tool says "work on segment 3," it shows the rectangle. The user sees the actual score.

**Forgiving of messy source material.** Poor scans, handwritten annotations, unusual engraving — the tool doesn't care. It just displays pixels and tracks rectangles.

### What this gives up

**No playback.** The tool doesn't know the notes, so it can't play them.

**No audio matching.** Can't verify what the user is playing matches the score.

**No automatic rep detection.** User taps clean/rough manually.

**No content-level intelligence.** Can't suggest "these segments are musically similar" or "this is a typical passage for this composer."

For v1, all of these are acceptable losses. The core value (structured practice, tempo tracking, session recommendations) works without any of them.

### PDFKit specifics

iOS has `PDFKit` as a system framework. It handles:

- PDF display, scrolling, zooming
- Page rendering at arbitrary scales
- Coordinate transforms between screen and PDF space
- Basic annotations (which we may not use; custom overlays are simpler)

No third-party PDF library needed. This is critical for keeping dependency surface minimal.

---

## 5. Geometric Ordering and Sorting

Sheet music reading order is spatial and universal. This can be exploited to sort segments automatically.

### The rule

For any two segments on the same piece:

1. **Page comes first.** Lower page index → earlier.
2. **Within a page, system (line of music) top to bottom.** Systems are clusters of rectangles with significant vertical overlap.
3. **Within a system, left to right.** Smaller x-coordinate → earlier.

### System detection via vertical overlap

Two rectangles are "in the same system" if their y-ranges overlap by more than 50% of the smaller rectangle's height. Pseudocode:

```
func inSameSystem(a, b):
    overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
    smallerHeight = min(a.height, b.height)
    return overlap > smallerHeight * 0.5
```

This is heuristic but works for typical piano engravings.

### Sorting pseudocode

```
func musicalOrder(a, b):
    if a.pageIndex != b.pageIndex:
        return a.pageIndex < b.pageIndex
    if inSameSystem(a.rect, b.rect):
        return a.rect.minX < b.rect.minX
    return a.rect.midY < b.rect.midY
```

### Why this matters

**Users don't manage order.** They draw rectangles in whatever order is convenient. The tool figures out the musical sequence.

**The order is derived, not stored.** Every time segments change, the sorted list is recomputed. No migration, no sort field, no order corruption.

**Instant re-sort on every change.** SwiftUI reactivity handles this naturally. When a new rectangle is added, it slides into its correct position in the list with a brief animation.

### Edge cases

**Grand staff systems:** Piano has two staves per visual system. If a rectangle covers just the treble staff and another covers just the bass staff of the same grand staff, they won't vertically overlap. They'll sort as separate systems. For v1, we accept this — users are expected to draw rectangles spanning both staves. Handling grand staff detection is complexity that can wait.

**Overlapping rectangles:** If rectangles overlap, sort by left edge. Nested rectangles are weird to draw but don't break the algorithm.

**Page-spanning segments:** Multi-region segments (see section 6) sort by their first bounds. A segment starting on page 1 and continuing to page 2 sorts by the page-1 bounds.

---

## 6. Multi-Region Segments

Phrases in piano music commonly cross system boundaries. This is not rare; line breaks often fall at phrase endings, so the phrase continues on the next line. A single rectangle can't always capture the phrase cleanly.

### The data model

A segment can contain multiple rectangles (`bounds` is an array, not a single rect). The musical phrase "bars 7-10" might have:

- Bounds 0: right side of system 2 (bars 7-8)
- Bounds 1: left side of system 3 (bars 9-10)

Both are part of one logical segment with one tempo, one set of attempts, one progression history.

### UI for creating multi-region segments

The primary interaction stays simple: draw a rectangle → segment created with single bounds.

For multi-region: after drawing, a toast appears briefly with "+ Add region" option. Tap "+ Add region" and the next rectangle drawn is attached to the existing segment instead of creating a new one.

This keeps the common case (single-region segments) fast while supporting the cross-system case without inventing a whole new interaction vocabulary.

### Sorting multi-region segments

Sort by the first bounds in reading order. A multi-region segment spanning bars 7-10 sorts at the position of its page-1/system-2 bounds, which is correct — the segment starts there even though it extends to page-1/system-3.

### Rendering

On the PDF, all bounds of a segment are highlighted with the same color, indicating they're one segment. During drill, show the first bounds cropped and zoomed (user plays through both naturally). A swipe or tap affordance can switch to other bounds for reference.

---

## 7. Drill Modes (Rep vs Time)

The single-measurement approach (count consecutive clean reps) didn't work for all segment lengths. Two modes emerged.

### Rep mode

For segments where a single rep takes more than ~10 seconds. Long enough that per-rep logging doesn't interrupt flow.

Flow:

- User sets up: metronome at tempo, segment displayed
- User plays the segment once
- User taps "Clean" or "Rough" at the natural pause after
- Counter increments on clean; resets on rough
- Target is N consecutive cleans (default 5)
- When target reached: celebration + prompt for next action

Matches the "deliberate practice" literature's consecutive-correct-reps paradigm.

### Time mode

For segments where a single rep is very short (a 1-bar drill in 2-3 seconds). Per-rep logging would be unacceptably frequent.

Flow:

- User sets up: metronome at tempo, segment displayed, duration chosen (default 60s)
- User plays continuously for the duration — drills the passage as many times as fits
- At end of duration, timer alerts
- User taps one of three options: Solid / Mixed / Rough
- Single assessment for the whole drill

This matches how short-passage drilling is traditionally done: "play it over and over until it's solid" is inherently time-boxed, not rep-counted.

### Per-segment default, per-session override

Each segment has a default drill mode. The user sets this once during segment configuration. For most segments, the default is fine forever.

But at drill start, the user can override the mode for this drill only. "I usually drill this in rep mode but today I feel like just running it for 60 seconds." One tap changes mode for this drill without changing the segment's default.

This flexibility recognizes that mode choice depends on mood and fatigue, not just segment length.

### Why three options for time mode (not two)

Two options (good/bad) is tempting for simplicity. Three options (solid/mixed/rough) is better because:

- "Mixed" captures the common reality of "I had some good reps and some bad ones"
- Without "mixed," users will hesitate at the prompt, unsure whether a so-so drill should be "good" or "bad"
- Three options feed richer signal to the recommendation engine (can map to different tempo actions)

Resist adding more options. Four or five becomes a rating scale, which requires thinking and defeats the purpose.

---

## 8. The Merge Concept

Independently mastered segments don't automatically play well together. Transitions are their own skill. The merge concept makes this first-class.

### The pedagogical idea

Practice methodology for hard passages, traditionally:

1. Practice small segments to mastery independently
2. When adjacent segments are both solid, combine them
3. Practice the combined passage (this tests the transition)
4. Repeat, building up larger merges
5. Eventually the whole piece is one big merge at target tempo

This is divide-and-conquer applied to repertoire. It's how serious teachers teach hard pieces.

### Data model

A merged segment references its children:

```
Segment {
    id
    kind: .atomic | .merged
    bounds: [SegmentBounds]  // for atomic; for merged, usually empty or derived
    childSegmentIds: [UUID]?  // populated for merged
    // other fields shared
}
```

A merged segment has its own tempo, its own drill mode, its own attempt history — treated identically to atomic segments by the drill system.

### Engine integration

When both child segments are at ≥85% of target with recent high clean-rate, the engine can prompt: "Bars 47-52 and 53-58 are both pretty solid. Want to merge them for transition practice?"

The merge starts at a tempo below the lower of the two children's tempos (because the transition is a new skill). Then progresses up normally.

### UI

The merged segment appears in the segments panel at the position of its first child. Children are indented below, slightly dimmed, still practicable individually. The merged segment has its own row at the parent level.

### Unmerging

If a merge is premature (can't clean it even at reduced tempo), the user can unmerge. The merged segment is deleted; children remain unchanged with their histories intact.

### When a piece is "done"

With merge in the picture, the natural endpoint is: the whole piece exists as one merged segment at target tempo, played cleanly across multiple sessions. That's a cleaner definition of "done" than "all atomic segments at target" because it implies transitions work.

---

## 9. Recommendation Engine and Pedagogy

The engine's job: given session history, suggest what to practice today and at what tempo. Rules are codified from practice pedagogy.

### Core principles from the literature

- **Mastery-gated progression, not time-gated.** Advance tempo based on clean-rate, not hours practiced.
- **Small increments.** 5 BPM at a time, not 15. Motor programs need to re-consolidate at new tempos.
- **Regress before grinding.** If stuck, drop 5 BPM, clean it, try again. Prevents practicing mistakes into muscle memory.
- **Sleep consolidates.** Tomorrow's starting tempo = yesterday's stable tempo, not yesterday's maximum.
- **Maintenance is distinct from advancement.** Once at target, practice becomes periodic verification, not daily drilling.
- **Whole-piece runs test integration but don't gate segment progression.** They reveal problems, don't advance individual segments.

### Specific rules

**Rule 1 — Tempo progression after a drill:**

- Clean-rate ≥ 80% → bump 5 BPM
- Clean-rate 60-80% → hold
- Clean-rate < 60% → regress 5 BPM
- Time mode maps: Solid = 0.9, Mixed = 0.7, Rough = 0.3

**Rule 2 — Done-at-target detection:**

- currentTempo ≥ finalTargetTempo AND last 3 sessions (distinct session IDs) all had clean-rate ≥ 0.8 at target
- Transitions segment to `.maintenance` status

**Rule 3 — Maintenance practice:**

- Maintenance segments appear in recommendations less often
- If a maintenance segment comes back rough (clean-rate < 0.6), returns to `.active`

**Rule 4 — Session priority scoring:**

```
priority = daysSinceLastPractice × distanceFromTargetTempo × statusMultiplier
```

Where:

- daysSinceLastPractice capped at 14 (no unbounded growth)
- distanceFromTargetTempo = max(1, (target - current) / 10)
- statusMultiplier: active=1.0, maintenance=0.3, archived=0.0
- New segments (never practiced) get priority boost

**Rule 5 — Session composition:**

- 1 warm-up (first segment, comfortable tempo)
- 3-5 push segments (top priority)
- Optional maintenance touches
- Optional whole-piece run suggestion (if ≥80% of segments near target)

### Why these specific numbers

The 80/60 thresholds, 5 BPM increments, 3 sessions for done — all come from common practice pedagogy adapted to be codifiable. They're not scientifically derived but represent conservative consensus of what teachers recommend.

The engine should make these constants configurable in code (not a settings UI) so the developer can tune them with experience.

### User override

Recommendations are suggestions. User can always:

- Skip a recommended segment
- Practice a segment not recommended
- Adjust tempo before drilling
- End the session early

The engine doesn't punish overrides. Over time it could learn from them, but v1 doesn't need that.

---

## 10. OCR Features (Experimental)

Two OCR features are in v1 as experimental capabilities. Both degrade gracefully — the app works identically whether they succeed or fail.

### Why "experimental" matters

OCR quality varies with source material. Clean engraved scores → 95%+ accuracy. Poor scans → 70% or worse. The features must never block the user flow. A failed OCR produces no banner, no error, no notification. Silent fallback to manual entry.

### Tempo OCR

Runs on import as a background task.

**Process:**

1. Render first page of PDF to image
2. Crop to top 15% of page (tempo marks usually appear above the first system)
3. Run `VNRecognizeTextRequest` with `recognitionLevel = .accurate`
4. Post-process detected text for tempo patterns:
   - Metronome marks: regex `[=]\s*(\d{2,3})` matches "= 76", "= 120"
   - Italian tempo terms: Largo, Lento, Adagio, Andante, Moderato, Allegro, Vivace, Presto (and modifiers)
5. Populate `Piece.detectedTempo` with extracted BPM

**User flow:**

- If detection succeeds: banner on piece detail view — "Detected tempo: 76 BPM. Use this?" [Use] [Dismiss]
- User confirms or dismisses; detected value remains on piece for reference
- If detection fails: no banner, user enters tempo manually if they want

**Limitations accepted for v1:**

- Only first-page tempo is detected; mid-piece tempo changes ignored
- Musical glyphs (like ♩) may not be recognized cleanly; parse from "=" onward
- Unusual fonts or poor scans may fail

### Bar-number OCR

Runs on import after tempo OCR completes.

**Process:**

1. For each page, render to image at 2x scale
2. Run full-page text recognition
3. Filter observations:
   - Numeric strings only
   - Small text (bar numbers are smaller than body text)
   - In reasonable range (1-300)
   - Near left edge of systems (bar numbers typically appear at system starts)
4. Store each detected number with its position as `BarNumberMapEntry`

**Usage during segmentation:**

- When user draws a rectangle, look up bar numbers whose positions fall within (or near, with 20pt margin) the rectangle
- If found: auto-name segment "Bars {min}-{max}"
- If not found: fall back to position-based naming ("Page 2 segment")

**Why this is worth implementing:**

- Gives segments human-readable names automatically
- Makes segments list much more scannable
- Eliminates a setup step users otherwise skip

**Failure modes handled silently:**

- Some bar numbers missed → those segments get fallback names
- Bar numbers detected on wrong pages or positions → outlier filtering by bounding box helps; user renames if needed

### Vision framework notes

Both features use Apple's Vision framework (`VNRecognizeTextRequest`), not Core ML. Core ML would only be needed for custom-trained models. Vision's built-in text recognition is sufficient, fast (100-300ms per page), on-device, and handles both features cleanly.

No third-party OCR needed. No cloud services. Everything runs locally.

---

## 11. Session Model Evolution

The session model went through a significant revision after v1.0 was implemented. This is documented in the session revision spec, but the reasoning is worth preserving.

### Original model (v1.0)

Session = a prescribed workout. Start session → tool picks segments → user drills them → session auto-ends when recommendations are exhausted.

### Why this was wrong

**Real practice is open-ended.** Users don't stop after 4 segments. They might do prescribed segments, then free-play, then come back to hard passages, then try running the whole piece.

**Data loss.** Anything after recommendations are done isn't captured. "Free practice" becomes invisible to the tool.

**Awkward end-of-recommendations moment.** Does the session end? Does the user start a new one? Neither option is graceful.

**Rigid.** Different days have different energies. Some days you want structure; some days you want to explore. The rigid model only supports one.

### Revised model (post-v1.0)

Session = user-controlled container. Starts when user taps "Start session," ends only when user taps "End session." Contains one or more **modules** (distinct practice activities).

Module kinds:

- **Guided practice:** Drilling recommended segments (the original behavior)
- **Free practice:** Open-ended play with no prescribed plan
- **Segmentation:** Creating or editing segments mid-session
- **Run-through:** Playing the whole piece with simple post-play assessment

Users switch between modules during a session. Each module has start/end timestamps and associated data.

### Why this is better

**Captures the full shape of practice.** Not just drills — free play, segmentation work, run-throughs all logged.

**Respects user autonomy.** Session continues as long as user wants. No surprise endings.

**Retrospective data is richer.** "I spent 20 min guided, 15 min free, 5 min run-through" is more informative than "I practiced for 40 minutes."

**Matches mental models.** Users think of practice as "I was at the piano from 5 to 6." The session as time container matches that.

### The "first visit with no segments" case

A piece with no segments can't do guided practice (nothing to recommend). But it CAN do free practice or run-through. The tool should not require segmentation before allowing practice.

This is a legitimate mode: "I imported this piece, haven't segmented it yet, but I want to just play for a while." The session model supports this — free-practice module, no segments needed.

### Mode picker at session start

When user taps "Start session":

- If segments exist: picker shows Guided / Free / Browse-only / (Run-through)
- If no segments: picker shows Free / Create segments / Browse-only

"Browse only" is an escape hatch — no session created, user just looks at the piece.

### First-session prompt for new pieces

When user opens a piece with zero segments, a gentle non-blocking banner:

> "No segments yet. Create some to use guided practice, or just practice freely."

Two options, both valid. The tool doesn't enforce segmentation.

### Session end

Only on explicit tap. Confirmation ("End this session? X modules, Y minutes."). On confirm: session summary screen shows the module timeline and highlights.

### Session summary

After end, show a timeline:

```
5:15 PM  Guided practice                 18:32
         • Bars 47-52: 4/5 clean at 85 BPM
         • Bars 53-58: 3/5 clean at 70 BPM
5:34 PM  Free practice                   12:45
5:47 PM  Run-through: Mixed              4:23
5:51 PM  Session ended
```

Plus highlights ("Bumped tempo on 2 segments, marked 1 as done at target") and optional notes field.

### Data migration

When loading v1.0 persisted data: wrap each existing session in a synthetic guided-practice module covering its duration. All attempts tagged to that synthetic module. Update persisted version number. Lossless migration.

---

## 12. UI Flow and Default State

This is where the product is currently being refined. The v1.0 implementation had issues with default state and mode conflation.

### Observed friction in v1.0

When a user taps a piece, they land in segment-editing mode by default. Practice is accessed via a small `>` button.

Problems:

- First-time users have nothing to edit (no segments yet) but see edit tools prominently
- Return users who just want to practice have edit tools cluttering the view
- Practice affordance is weak (small icon) when it should be the most obvious action
- No way to just "look at" a piece without entering edit mode
- No path for "practice without segmenting first"

### The three user mindsets when opening a piece

**"I want to practice right now."** Most common, daily occurrence. User wants zero friction to playing.

**"I want to understand progress on this piece."** Less frequent but important. User reviews segments, tempos, status, trajectories.

**"I want to modify the structure."** Least frequent. Editorial work.

V1.0 made the third mindset the default, which is backwards.

### The revised default: piece dashboard

Tapping a piece lands in a dashboard view:

- PDF on left, read-only (segments shown as highlights, not editable here)
- Segments panel on right, showing segments with stats
- "Practice" button prominent in header (primary action)
- "Edit segments" button secondary, in header or menu
- Pieces with no segments show a gentle prompt banner

The dashboard handles all three mindsets:

- Practice mindset: tap Practice, one action
- Understand mindset: browse segments panel, tap one to see stats
- Modify mindset: tap Edit segments, enter edit mode

### The adaptive Practice button

Practice button behavior depends on piece state:

**Piece has segments:**
Tap → mode picker (Guided / Free / Browse / Run-through) → user picks → session starts

**Piece has no segments:**
Tap → mode picker (Free / Create segments / Browse) → user picks → appropriate action

- Free → session starts in free practice mode
- Create segments → enters edit mode
- Browse → dismisses, user stays in dashboard

Practice is always a valid action, even for unsegmented pieces. The tool gracefully handles zero-segment state.

### First-visit banner

When a piece has zero segments and user opens the dashboard:

Non-blocking banner at top of segments panel:

> "No segments yet. [Create some] to use guided practice, or just [Practice freely]."

Both buttons are valid. User can also ignore the banner and explore the PDF.

This replaces any "forced setup" flow. The user can practice immediately if they want.

### Edit mode as secondary

Edit mode is entered explicitly via "Edit segments" button. In edit mode:

- Segmentation toolbar appears
- Rectangles become interactive (drag to move, corners to resize)
- "Done" button in header returns to dashboard

Edit mode is a distinct state from dashboard, not a default state.

### Segment stats — inline expansion

When tapping a segment in the panel, the row expands inline to show:

- Tempo history chart
- Recent attempts list
- Status indicators
- Actions (delete, merge, etc.)

This gives the "browsing view" without needing to navigate to a separate screen. For v1, inline expansion is simpler. A dedicated segment detail screen can come later for richer analysis.

### Navigation model

Library → Piece dashboard (default) → Edit mode OR Session mode

Dashboard is home base. Edit and session are trips away. Always return to dashboard when done.

This mirrors other iOS apps: Photos (library → photo view → edit), Notes (folder → note → edit). Edit is not default; view is.

---

## 13. Rendering and Technical Stack

### Platform

- iPadOS 17.0 minimum (for `@Observable`)
- Swift 5.9+
- SwiftUI exclusively
- Landscape orientation only on iPad

### Key frameworks

- **PDFKit:** PDF display, rendering, coordinate handling
- **Vision:** Text recognition for OCR features
- **AVFoundation:** Metronome audio
- **Observation:** `@Observable` for reactive state

### Key architectural choices

**No third-party dependencies.** Everything in v1 uses Apple's frameworks. Reduces attack surface, simplifies builds, avoids churn.

**@Observable over ObservableObject.** Better granularity for reactive updates during rapid state changes (drawing rectangles, drill tapping).

**Single logical coordinate space for segments.** All bounds stored in PDF coordinate space (bottom-left origin). Conversions happen at display time, not storage time.

**JSON persistence.** Not SwiftData or CoreData. Simpler, debuggable, no migration complexity for the small dataset size.

**Custom overlays on PDFKit.** For rendering segment rectangles, use SwiftUI overlays positioned via PDFKit's coordinate transforms. Don't use PDFKit's annotation system (too complex for our needs).

### Why NOT to use various alternatives

**Why not a notation rendering library (Verovio, OSMD):** We're not rendering notation. PDFKit displaying the source PDF is sufficient and dramatically simpler.

**Why not MusicXML anywhere:** Product philosophy is to avoid notation understanding. MusicXML would be a gateway drug to notation editing, which we explicitly don't do.

**Why not Core ML for OCR:** Vision's built-in text recognition is sufficient. Core ML would only help if we trained custom models for notation-specific detection, which we don't.

**Why not cloud services for anything:** Privacy, simplicity, no ongoing costs. Everything on-device.

---

## 14. Free Practice and the Minimum Case

The product should work even if the user does nothing but open a piece and play.

### The minimum viable interaction

1. User imports a PDF
2. User opens the piece
3. User taps "Practice" → picks "Free practice"
4. Session starts; tool tracks time
5. User plays piano while looking at the PDF
6. User ends session

No segments. No tempo configuration. No recommendations. Just time tracking and a PDF reader.

This is a valid use of the tool. Some users will always use it this way. Others will start here and graduate to structured practice over time.

### Why this matters

**Respects user autonomy.** Users who aren't ready to segment shouldn't be forced to.

**Onboarding gradient.** New users can get value immediately without configuration. They learn structured practice by using the tool, not by reading docs.

**Practice is still logged.** Even free practice produces data: duration, frequency, piece engagement. Users can see "I practiced this piece for 3 hours last week" even with zero segments.

### What free practice captures

**By default:** duration, piece identity, session timestamps. That's it.

**Optional user input:** notes ("Worked on the left-hand voicing"), which are searchable later.

**Not captured:** specific passages worked on, tempos attempted, clean/rough assessments. These require structure that free practice explicitly doesn't have.

### Ad-hoc drilling within free practice

Even in free practice, users can tap a segment (if any exist) and drill it. The attempt is logged against the free-practice module, not a guided module. This captures the data without forcing mode switching.

### When to introduce structure

The tool should not aggressively push users toward segmentation. Gentle nudges only:

- First-visit banner for unsegmented pieces
- Optional prompt during free practice: "Want to create a segment for what you're working on?" (v1.5+, maybe)

If the user prefers to always do free practice, the tool should respect that and still be useful.

---

## 15. Scope Discipline and Explicit Cuts

A critical theme throughout the conversation: cutting scope aggressively.

### Things cut from original vision

- AI tutoring features
- OMR integration
- MusicXML support
- Audio analysis
- Notation editing
- Multi-device sync (for v1)
- User accounts
- Monetization
- Teacher/student features
- Gamification

### Things cut even from the narrowed notation-editor spec

- Notation rendering inside the app
- Chord support, multiple voices
- Beaming of notes
- Engraving quality optimization
- Undo/redo

### Things cut from the practice-log spec during design

- Per-segment configuration popover during segmentation (replaced with bulk draw + defaults)
- Sequential segment numbering (replaced with position-based names)
- Complex session planning upfront (replaced with simple mode picker)
- Apple Pencil-specific features
- Haptics (nice to have, not essential)
- Notifications

### The discipline

For every feature proposed, the question is: "Is this load-bearing for v1?" Load-bearing means: without it, the core value (structured practice tracking) doesn't work for the developer's actual use case.

Most features fail this test. Most are nice-to-haves that can wait.

### Why this matters for coding agents

When Claude Code is implementing features, it will be tempted to add things: better error handling for edge cases, helpful UI elements for ambiguous states, accessibility features, etc. Some of these are valuable; many are scope creep.

**When in doubt: don't add it.** v1 ships faster and simpler. Improvements come in v1.5, v1.6, etc. The spec documents contain explicit non-goals — respect them.

Any feature not explicitly in the spec should be discussed before implementation. This prevents "the agent accidentally built a whole settings screen" situations.

---

## 16. Product Philosophy (Free, Personal, Focused)

### Free as in no cost

The app is free. No payment, no subscription, no ads, no data monetization. The developer absorbs the minimal costs (Apple developer account, optional hosting).

### Why free

**Removes friction to adoption.** Niche audience means every pricing decision loses users.

**Matches motivation.** Tool is built because the developer needs it. Charging creates obligations that don't fit the relationship.

**Cleaner positioning.** MuseScore is free; comparing against free products while charging creates awkward "is it worth it" conversations.

**Aligns with personal-tool ethos.** A tool you built for yourself and also share feels different from a product you sell.

### Not a business

Explicit: this is not a business. No growth metrics, no user acquisition, no support SLAs, no roadmap accountability.

The tool exists because the developer wanted it to exist. Others can use it or not. Feedback is welcome but not obligatory. Features are added when the developer wants them, not when users demand them.

This frame reduces pressure and keeps the tool aligned with its original purpose.

### Small surface area is a feature

Every feature not built is one less thing to maintain, document, debug, or explain. A small tool that does one thing well is more valuable than a bloated tool that does many things poorly.

The notation-editor branch of the project was, in retrospect, heading toward the bloated-tool failure mode. The practice-log form is deliberately narrow.

### Implications for implementation

- No analytics or telemetry (privacy, and also: don't care about user behavior at scale)
- No crash reporting SDKs (fix bugs when they affect the developer)
- No feature flags (no A/B testing, no staged rollouts)
- No marketing surfaces (no App Store screenshots touting features)
- No update nagging (users see new features when they use the app)

The app is an honest tool. It does what it does. It doesn't pretend to be more.

---

## Appendix: Key Decisions Log

A condensed list of the most important decisions made during design, in roughly chronological order:

1. **Pivot from notation editor to practice log.** The core product shift that made everything else tractable.

2. **PDFs as images, rectangles as segments.** The architectural choice that avoided OMR and notation rendering.

3. **Geometric sorting with first-bounds rule.** Automatic musical ordering without user management.

4. **Multi-region segments for cross-system phrases.** Real piano music needs this.

5. **Two drill modes (rep and time).** Different segment lengths need different measurement primitives.

6. **Merge concept for transition practice.** First-class support for divide-and-conquer methodology.

7. **Recommendation engine with specific thresholds.** 80/60 clean-rate rules, 5 BPM increments, 3-session done rule.

8. **Tempo and bar-number OCR as experimental.** Graceful degradation, user confirmation required.

9. **Open-ended sessions with modules.** Session as container, not prescribed workout.

10. **Dashboard as piece default view.** Edit mode secondary, practice prominent.

11. **Free practice as valid mode.** Users can practice without any configuration.

12. **Free, personal, no business framing.** Shapes decisions about features, tracking, and priorities.

---

_End of conversation export. Combined with the v1 spec and session revision spec, this document provides context for ongoing implementation work. When in doubt about a decision, reference these documents. When they're silent, ask._
