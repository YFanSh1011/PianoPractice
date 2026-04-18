# Piano Practice Log — Session Audio Recording (Addendum to v1 Spec)

This document specifies optional audio recording of practice sessions and a review surface for listening back, sliced by module. It is an addendum to the v1 spec, the Session Model Revision addendum, and the Piece Default View Revision addendum. Anything not mentioned here is unchanged.

This addendum **supersedes** the corresponding non-goal lines in prior specs:

- V1 Roadmap §"explicit non-goals": "No audio analysis" — unchanged. This feature does not analyze audio, only records and plays it back.
- Session Model Revision addendum §8: ❌ "Recording audio during sessions" — **reversed**. Audio recording is now an opt-in feature per session.
- Session Model Revision addendum §8: ❌ "Transcription or analysis of what was played" — **unchanged**. Still out of scope.

---

## 1. Motivation

A core practice technique — well-documented in the deep research report and in the developer's own workflow — is "record yourself, listen back." Players hear mistakes in playback that they miss in the moment. Tempo drift, rushed passages, uneven articulation, and expressive problems are all more audible from the outside.

The v1 spec excluded recording on the grounds that it would drag in audio analysis. That framing was wrong: **recording for playback is not analysis**. The file is write-once, read-only, and carries no interpretation. Users judge their own playing with their own ears — the tool just makes the audio available.

This addendum adds recording as a strictly optional, opt-in-per-session capability. The core practice-log product does not depend on it. A user who never enables it should see no change to their experience.

---

## 2. Scope

### In scope

- Per-session audio recording, opt-in at session start.
- Continuous recording for the duration of the session (start to end).
- Module-boundary bookmarks: playback can jump to the start of each module (guided / free / run-through / segmentation).
- A session-review surface that lists past sessions and plays module slices.
- Manual deletion of a session's audio recording, independent of the session's practice data.
- Graceful handling of mic-permission denial, app interruption, and low storage.

### Non-goals (explicit)

- ❌ Audio analysis of any kind (pitch detection, onset detection, tempo detection, transcription).
- ❌ Per-attempt or per-segment bookmarks within a module. Module boundaries only.
- ❌ Waveform scrubbing or fine-grained seeking within a slice. Play / pause / jump-to-slice only.
- ❌ Mid-session toggle. Recording state is fixed at session start.
- ❌ Global "always record" preference. Decision is made per session.
- ❌ Export, share, or transfer of audio files out of the app.
- ❌ Background recording. If the app is backgrounded or interrupted, recording ends.
- ❌ Editing, trimming, or annotating recordings.
- ❌ Metronome suppression or click-removal DSP while recording.
- ❌ Auto-deletion or retention policies. Recordings persist until the user deletes them.
- ❌ Cloud sync or backup of recordings.

---

## 3. Data Model Additions

A new optional field on `Session`:

```
Session:
  ... existing fields ...
  audioRecording: AudioRecording?   // nil if recording was not enabled or did not start
```

A new type:

```
AudioRecording:
  fileURL: URL                // on-device, app sandbox (Documents/recordings/{sessionId}.m4a)
  startedAt: Date             // absolute wall-clock start of the recording
  endedAt: Date?              // nil while recording; set on stop
  durationSeconds: Double     // derived; populated on stop
  endReason: RecordingEndReason
  // No analysis, no metadata beyond what's here.

RecordingEndReason:
  .sessionEnded         // normal stop
  .appBackgrounded      // iOS sent the app to background
  .interrupted          // phone call, Siri, other audio session interruption
  .storageLow           // aborted mid-session due to free space
  .userDeleted          // audio file deleted, but the record stays for audit (see §7)
```

Module timestamps are already recorded as part of the session model (start/end per module). The review UI computes slice offsets by subtracting `AudioRecording.startedAt` from each module's start/end. **No separate bookmark records are stored.** Bookmarks are derived from existing module data at review time.

### Important: audio ≠ practice data

`AudioRecording` is metadata about an audio artifact. It is separate from `Session`, its modules, and its attempts. Deleting `AudioRecording.fileURL` (see §7) does **not** delete or modify:

- The session's start/end times or total duration.
- Module records (kind, start, end).
- Attempt records (tempo, outcome, timestamp, reps / duration).
- The recommendation engine's memory of what happened.

Practice statistics remain intact indefinitely. Audio is the disposable layer.

---

## 4. Session-Start Toggle

In `StartSessionSheet`, below the existing first-module picker, add:

- **Toggle label:** "Record audio"
- **Default:** off.
- **Helper text (below label, small):** "Capture this session for playback. Stored on device only."
- **Behavior:**
  - If off → session starts normally, `audioRecording` stays nil.
  - If on → request microphone permission if not already granted.
    - Granted → recording starts when the session starts.
    - Denied → toggle flips back off; inline hint appears: "Microphone access denied. Enable in Settings to record." The session can still be started without recording.
  - Available storage is checked when the toggle is flipped on. If below threshold (see §8), the toggle becomes disabled with a hint: "Not enough free space to record."

The toggle does not persist across sessions. Each session-start sheet opens with the toggle off.

---

## 5. Recording Lifecycle

### 5.1 Start

The recording starts at the same moment the session starts (`Session.startedAt`). The audio file is created in `Documents/recordings/{sessionId}.m4a`. Format: AAC, mono, 44.1 kHz, ~128 kbps (target ~1 MB/minute).

`AudioRecording.startedAt` is captured at the moment `AVAudioRecorder.record()` returns true. In the rare case of a small gap between `Session.startedAt` and the audio actually opening, module offsets in the review UI are computed relative to `AudioRecording.startedAt`, not `Session.startedAt`, so slices line up with what was actually captured.

### 5.2 During recording

- A small indicator — a filled red dot with the text "REC" — appears in the toolbar next to the session indicator. No banners, no flashing, no waveform.
- The metronome continues to play normally. Users are expected to use headphones if they want a clean recording. No suppression, no DSP.
- Segmentation modules are recorded alongside playing modules. (Users may speak notes aloud, or simply have silence. Not a problem.)

### 5.3 Stop — normal

When the user ends the session, the recorder stops, `endedAt` and `durationSeconds` are populated, `endReason = .sessionEnded`.

### 5.4 Stop — interrupted

If the app is backgrounded, receives an `AVAudioSession` interruption (call, Siri, other app), or the user plugs/unplugs audio hardware in a way that invalidates the route:

- Recording stops cleanly at the point of interruption.
- `endReason` is set appropriately (`.appBackgrounded` or `.interrupted`).
- **The session continues.** Modules and attempts logged after this point have no audio. Session summary and review show a clear marker: "Recording ended at mm:ss (app backgrounded)."
- No attempt is made to resume recording if the app returns to foreground. Audio is a single contiguous artifact per session or nothing.

### 5.5 Stop — storage low mid-session

If disk space drops below a hard threshold while recording:

- Recording stops, `endReason = .storageLow`.
- A non-blocking alert is shown once: "Recording stopped — low storage."
- Session continues without audio.

---

## 6. Session Review Surface

### 6.1 Access points

Two entry points; no new top-level tab.

1. **From the session summary.** After a user ends a session, the existing `SessionSummaryView` gains a "Listen to this session" button, shown only when `audioRecording` exists and has a non-empty file. Taps open the review for that session.
2. **From the piece dashboard.** A "Past sessions" section lists past sessions for the piece, newest first, with: date, duration, module summary (e.g., "guided · free · run-through"), and a small speaker icon on rows that have audio. Tap opens the review for that session. Rows without audio are still tappable and show a text-only session summary (no player).

### 6.2 Review UI

Layout:

- **Header:** session date, total duration, piece title.
- **Timeline strip:** a horizontal bar representing session duration, divided into colored bands by module. Band colors match the existing module-kind colors used elsewhere. Each band is labeled with kind + duration (e.g., "Guided · 18:04").
- **Module list:** below the strip, a vertical list of modules, each row showing kind, start offset, duration, and a play button.
- **Transport controls:** play / pause / stop. A "current position" readout (mm:ss / mm:ss).

Interactions:

- Tap a band on the strip → playback starts at that module's offset.
- Tap the play button on a module row → same.
- Tap play at header level → plays from the start of the recording.
- Tap a different module during playback → jumps to that module's offset. No crossfade.
- Playback stops at the end of the tapped module by default (bounded slice playback). A small "continue past module" toggle in the transport lets the user play through module boundaries if they want.

No waveform, no scrubber, no variable-speed playback, no loop button. These can come later if the developer finds they want them.

### 6.3 Partial / interrupted recordings

If `endReason` is not `.sessionEnded`, the timeline strip ends at `durationSeconds` rather than session duration. The post-recording portion of the session is rendered as a greyed-out "no audio" band with an explanatory caption.

---

## 7. Deletion

A user can delete a session's audio recording. **Practice data is never deleted by this action.**

### 7.1 Where

On the review screen, an overflow menu has "Delete recording." A destructive confirmation alert: "Delete this audio recording? Practice data (attempts, tempos, duration) will be kept."

### 7.2 What happens

- The file at `AudioRecording.fileURL` is deleted.
- `AudioRecording` on the session is updated: `fileURL` cleared (or sentinel value), `endReason = .userDeleted`.
- The session, its modules, and its attempts are untouched.
- Review UI for that session afterwards: shows the module timeline as a read-only list (no play affordances), with a caption "Audio deleted."
- From the piece dashboard's "Past sessions" list, the speaker icon disappears from that row. The session row remains.

### 7.3 Bulk or piece-level deletion

Out of scope for this addendum. If a user deletes an entire piece, associated session audio is deleted as part of normal cleanup (this falls out of existing piece-deletion logic once recordings live in a piece-scoped directory or are referenced correctly).

### 7.4 Storage indicator

In Settings, a new row: "Audio recordings — X.Y GB used." Taps into a list of all sessions with audio, sorted by size, with per-row delete. This gives users a single place to free space without hunting through pieces.

---

## 8. Permissions and Storage

### 8.1 Microphone permission

- Add `NSMicrophoneUsageDescription` to `Info.plist`: "Used to record your practice sessions for playback. Recordings stay on your device."
- First time the session-start toggle is flipped on, `AVAudioSession.requestRecordPermission` is called.
- If denied, the toggle flips back off and an inline hint offers a deep link to Settings.
- Permission is never requested preemptively (not at app launch, not at first piece import). Only when the user opts in.

### 8.2 Storage threshold

- **Start threshold:** do not allow enabling the recording toggle if less than 500 MB free.
- **Mid-session threshold:** stop recording if free space drops below 100 MB during a session (§5.5).
- Numbers are heuristics; implementation may tune them. The principle: don't fill the user's device silently.

### 8.3 Audio session category

Use `AVAudioSession` category `.playAndRecord` with option `.mixWithOthers` disabled while recording (prevents other app audio from contaminating the recording) and `.defaultToSpeaker` so metronome output still uses speakers if no headphones are connected. When not recording, the existing `.playback` category from the metronome spec is used.

---

## 9. UX Discipline — Intrusion Budget

This feature is designed to be invisible when off and minimal when on. Specifically:

- A user who never toggles the recording on sees **zero** new UI surface (toggle is off-by-default and is just one row in `StartSessionSheet`).
- A user who does toggle it on sees:
  - One small "REC" dot while recording.
  - One button on the session summary.
  - A "Past sessions" section on the piece dashboard.
  - One row in Settings.
- No popups, no coach marks, no "try recording!" nudges.

When in doubt during implementation: err toward hiding the affordance. This is a power-user feature that self-discovers.

---

## 10. Implementation Notes (Non-Binding)

- New service: `AudioRecordingService`, owning an `AVAudioRecorder` instance, exposing `start(sessionId:)`, `stop(reason:)`, and publishing its state (`.idle | .recording | .stopped(reason)`). One instance lives on `AppState` or equivalent.
- Observe `AVAudioSession.interruptionNotification` and `UIApplication.willResignActiveNotification` to drive `.appBackgrounded` / `.interrupted` stops.
- Review playback: a separate `AudioPlaybackService` using `AVAudioPlayer` (simpler than `AVAudioEngine` for this use case). Scoped to the review view's lifetime.
- Module offsets for the review timeline are computed in the view layer from existing `SessionModule.startedAt` values and `AudioRecording.startedAt`. No schema change for bookmarks.
- File naming: `{sessionId}.m4a` in `Documents/recordings/`. Keep it flat for v1.5; re-org into per-piece folders only if deletion semantics require it.
- `endReason = .userDeleted` exists so the UI can distinguish "recording was never taken" (`audioRecording == nil`) from "recording existed but user deleted it" (`audioRecording != nil && fileURL` absent). This matters for review rendering.

---

## 11. Acceptance Criteria

A build satisfies this addendum when:

1. The session-start sheet shows a "Record audio" toggle, off by default, that persists only for the current sheet.
2. Flipping the toggle on for the first time prompts for microphone permission; denying it returns the toggle to off with a visible hint.
3. With recording enabled, starting a session creates an audio file at `Documents/recordings/{sessionId}.m4a` within one second of the session starting.
4. A small "● REC" indicator is visible in the toolbar while recording; no other recording-related chrome appears.
5. Ending the session finalizes the audio file and populates `AudioRecording.endedAt` and `durationSeconds`.
6. Backgrounding the app mid-session ends recording cleanly with `endReason = .appBackgrounded`; the session itself continues.
7. Session summary shows a "Listen to this session" entry point when audio exists.
8. The piece dashboard lists past sessions with a speaker icon for those with audio; tapping opens the review.
9. The review UI renders a module-banded timeline; tapping a band plays that module's slice and stops at its boundary.
10. Deleting a session's audio removes the file but leaves the session, modules, and attempts untouched; the review UI then shows the timeline without play affordances.
11. Settings shows total audio storage used and allows per-session deletion.
12. Metronome continues to play normally while recording; no DSP is applied.
13. A user who never enables recording sees no new UI beyond the one toggle in the session-start sheet.
