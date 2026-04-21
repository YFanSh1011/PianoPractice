# Metronome — Accented Downbeat + Time Signatures + Volume

**Type:** Improvement (largest reported usability issue)
**Reporter:** developer (self, after ~5 min use)
**Priority:** high — metronome is core to drill UX
**Status:** spec'd, ready for engineering

## Problem

The metronome currently plays identical clicks on every beat regardless of time signature. Users can't hear where the measure begins, which defeats the primary reason to use a metronome over a quartz-crystal tick. There is also no volume control — in quiet rooms or with headphones off, the click can be too loud.

The data model already supports time signatures (`Piece.beatsPerMeasure`, `Segment.beatsPerMeasureOverride`, added in commit a61bc22), and the drill UI already counts beats (`DrillScreen.startBeatPulse()` tracks `currentBeat % beatsPerMeasure`). What's missing is: (a) threading beat-index into the audio service, (b) a distinguishable click for the downbeat, (c) sub-accent logic for compound and composite meters, and (d) a volume control in the session UI.

## Expected behavior

- The first beat of every measure plays an **accent click** (higher pitch).
- In compound and composite meters, **sub-accents** mark the interior group boundaries.
- Time signature is a property of the piece (with optional per-segment override — already in the model).
- Users can set the time signature from the piece meta editor using a small picker.
- Users can lower metronome volume from within session controls during practice.

## Supported time signatures (v1.5)

| Category | Meters | Accent pattern |
|---|---|---|
| Simple duple | 2/4 | S w |
| Simple triple | 3/4 | S w w |
| Simple quadruple | 4/4 | S w s w |
| Compound duple | 6/8 | S w w s w w |
| Compound triple | 9/8 | S w w s w w s w w |
| Compound quadruple | 12/8 | S w w s w w s w w s w w |
| Composite | 5/4, 5/8 | 3+2: S w w s w &nbsp;&nbsp;|&nbsp;&nbsp; 2+3: S w s w w |
| Composite | 7/4, 7/8 | 4+3: S w s w s w w &nbsp;&nbsp;|&nbsp;&nbsp; 3+4: S w w s w s w |
| Composite | 11/8 | configurable |

S = strong (downbeat accent), s = sub-accent (higher pitch than weak, lower than strong — or same as strong, see open question #3), w = weak (normal click).

Composite meters need user-selectable grouping. Default to left-heavy (e.g. 5/4 = 3+2, 7/8 = 4+3) but expose the choice on the piece meta editor.

## PM decisions / open questions

1. **Click sounds.** Recommend: reuse the existing click sample pitch-shifted — strong beat plays the sample up a minor third (or a perfect fifth for clearer distinction), weak beat plays it as-is. This avoids shipping a second audio asset. Alternative: a second bundled WAV. **Decide before implementation.**

2. **Sub-accent vs. strong accent.** Recommend: v1.5 uses only two levels (strong on group-start beats, weak everywhere else). In 4/4 this means beats 1 and 3 both get the strong click; in 6/8, beats 1 and 4 both get the strong click. Simpler code, audibly correct for most meters. Three-level accents (strong / medium / weak) can come later if the developer finds 4/4 too "square."

3. **Volume control location.** Recommend: a small horizontal slider in `SessionControlsPanel` visible while a session is active. No global default in Settings for v1.5 — one knob, in the place where it matters. State persists within the app process; resets to full volume on cold launch. (If the user wants cross-session persistence later, we move it to Settings.)

4. **Volume range.** Recommend: 0–100% with no hard mute (muting defeats the purpose). 0% is roughly −30 dB below full; below that the click is inaudible anyway.

5. **Time-signature picker UI.** Recommend: in the existing piece meta editor (`PieceMetaEditor.swift`), add a menu / segmented control with the meters above. For composite meters, a second row appears for grouping. Minimal surface, inline.

6. **Per-segment override.** Already in the model (`Segment.beatsPerMeasureOverride`). Do we expose it in v1.5? Recommend: **no, not yet** — piece-level only. Segment override stays in the data model but is unused in UI until someone complains. Avoid premature surface.

## Grounding — file:line pointers

- `Piano-Practice-Accompany/Services/MetronomeService.swift:86–102` — `scheduleLoop()` / `playOneClick()`. Currently stateless; needs beat-index awareness and two (or more) click buffers.
- `Piano-Practice-Accompany/Models/Piece.swift:24–26` — `beatsPerMeasure: Int?` field already present.
- `Piano-Practice-Accompany/Models/Segment.swift:57–59` — `beatsPerMeasureOverride: Int?` already present. For composite meters, we also need a `beatGrouping: [Int]?` on `Piece` (e.g. `[3, 2]` for 5/4). **New field.**
- `Piano-Practice-Accompany/Views/DrillScreen.swift:65–67` — `beatsPerMeasure` computed; `:598–611` — `startBeatPulse()` already tracks current beat. The service should consume the same beat index, not maintain a parallel counter.
- `Piano-Practice-Accompany/Views/SessionControlsPanel.swift` — add volume slider here.
- `Piano-Practice-Accompany/Views/PieceMetaEditor.swift` — add time-signature picker + grouping picker here.

## Acceptance criteria

1. Setting a piece's time signature to 4/4 plays a clearly distinguishable accent on every fourth click. Changing to 3/4 changes the accent period accordingly.
2. 6/8 plays accents on beats 1 and 4. 5/4 with grouping 3+2 plays accents on beats 1 and 4; with 2+3, on beats 1 and 3.
3. 11/8 is settable with user-defined grouping that sums to 11.
4. Volume slider in `SessionControlsPanel` audibly attenuates the click in real time. Full-right = current loudness; full-left = near-inaudible (no hard mute needed).
5. Piece meta editor exposes the time-signature picker and (when composite) the grouping picker. Piece import flow defaults new pieces to 4/4.
6. Existing pieces with `beatsPerMeasure == nil` default to 4/4 at runtime — no migration needed.
7. The drill screen's beat-pulse dots (`DrillScreen.metronomeDots`) stay in sync with the audio accents; they don't drift because both read the same beat counter.

## Out of scope

- Three-level accent (strong / medium / weak) beyond the two-level scheme above.
- Per-segment time signature override in the UI.
- Tempo changes mid-measure, swing, triplet feel, ritardando.
- Haptic ticks (explicitly cut from v1 spec).
- Pitched melodic click or drum-kit samples.
- Visual time-signature display on the PDF.
