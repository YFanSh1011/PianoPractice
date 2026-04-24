# Metronome — Lower Default Volume + Recording-Time Auto-Attenuation

**Type:** Improvement (audio quality — reduces metronome bleed into recordings)
**Reporter:** developer (dog-food, 2026-04-24)
**Priority:** medium — recording quality is the reason audio was added; bleed undermines the feature
**Status:** ready for engineering

## Problem

Recording quality is degraded by the metronome click being too loud in the room. The default metronome volume is **1.0** (full), and nothing attenuates it while a recording is active — the mic picks up the click at the same level the user plays piano, often louder.

The user reports recordings feel "noisy" and has asked the default volume be "tuned down slowly by default." The fix is two small changes (new default + auto-cap during recording) plus persisting the user's volume choice across launches (currently process-scoped).

## User stories

- **US-1:** *As a pianist starting a drill, I want the default metronome volume to be audible-but-unobtrusive — not full blast.*
- **US-2:** *As a pianist recording a session, I want the metronome automatically quieter so the recording is usable.*
- **US-3:** *As a pianist who's set my preferred metronome volume, I don't want to re-set it every time I open the app.*

## Proposed changes

### 1. Default volume lowered to 0.5

- `Piano-Practice-Accompany/Services/MetronomeService.swift:14` — change initial value of `MetronomeSettings.shared.volume` from `1.0` to `0.5`.
- This becomes the default **only** for a fresh install; existing users have whatever value they've previously moved the slider to (see persistence below).

### 2. Recording-time auto-cap at 0.3

When a recording is active (`AudioRecordingService.isRecording == true`), the metronome's **effective** output volume is clamped to `min(userVolume, 0.3)`:

- The slider in `SessionControlsPanel.swift` continues to accept values from 0.0 to 1.0 — we do not restrict what the user can set.
- The player node (or whatever layer multiplies the click-buffer gain) applies the clamp at render time.
- Render-time clamp means we don't fight the slider; we don't show a changed value; we just cap the audio level going out to the speakers.
- The slider itself carries a small visual indicator (e.g., a subtle "🔴 Recording-capped" caption beneath it) when a recording is active and `userVolume > 0.3`.

Rationale for this over "force-move the slider": the slider is the user's intent. The cap is the recording session's constraint. Keeping them separate lets the metronome snap back to the user's intended level the moment recording ends.

### 3. Persistence across launches

Currently `MetronomeSettings.shared.volume` is a process-scoped `Float`. Add read/write via `UserDefaults` under the key `"metronome.volume"`:

- On app launch, read the stored value (fall back to 0.5 if absent).
- On each set of `volume`, write the new value.
- Bounded to `[0.0, 1.0]` on write.

Small change, one file. No new dependencies.

## Grounding

- `Piano-Practice-Accompany/Services/MetronomeService.swift:14` — current default 1.0.
- `Piano-Practice-Accompany/Services/AudioRecordingService.swift:122–128` — recording is AAC mono 128 kbps; no metronome coupling today. The attenuation logic does not need to live in AudioRecordingService — it's cleaner to have `MetronomeService` observe recording state via a published property on `AudioRecordingService` (or inject a shared reference) and apply the clamp in its own render path.
- `Piano-Practice-Accompany/Views/SessionControlsPanel.swift:89–111` — slider UI; also gets the "recording-capped" indicator.

## Acceptance criteria

1. **Fresh install:** opening the first session shows the metronome volume slider at 0.5 position. Starting a metronome at that level plays a click that is audible but noticeably quieter than before.
2. **Persistence:** moving the slider to 0.8, force-quitting, and relaunching: the slider reads 0.8 on the next session.
3. **Recording-time cap:** with user volume at 0.8 and a recording active, the click is clamped to 0.3 loudness at the speakers. The slider still visually reads 0.8. A "recording-capped" hint is visible.
4. **Post-recording restore:** ending the recording (via session end or interruption) restores the click to the full user-set volume (0.8 in the example) within one beat.
5. **No regression** in accent logic — downbeat and sub-accent hits still trigger the same click-sample selection; only the output gain is clamped.
6. **Volume 0.0 behavior:** the slider can still be set to 0.0 (near-silent). No hard mute is introduced.

## Non-goals

- DSP click removal from the recorded audio.
- Side-chain ducking (reducing metronome when the piano signal is detected).
- Separate mic input channel or external-mic support.
- Per-piece metronome volume.
- Haptic metronome (already explicitly cut from v1).
- UI for the 0.3 recording cap (it's a hardcoded default; no knob).

## Open questions

- **Default value 0.5 vs. 0.4 vs. 0.6.** Pre-committed at 0.5 as a musically reasonable middle. Flip if 0.4 or 0.6 is preferred — one-line change.
- **Recording cap 0.3 vs. 0.25.** Pre-committed at 0.3 as audible-but-modest. Flip if 0.25 is preferred.
- **Indicator placement.** Under the slider is pre-committed; alternative is a dedicated red dot on the metronome icon. Defer to the engineer's eye.
