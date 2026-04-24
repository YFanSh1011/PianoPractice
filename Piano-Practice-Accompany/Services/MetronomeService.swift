import Foundation
import AVFoundation
import Observation

/// Process-wide metronome settings exposed to any UI that needs to read
/// or mutate them (e.g. the session controls volume slider). Lives at
/// process scope so every `MetronomeService` instance reads the same
/// source of truth. Volume is persisted across launches via
/// `UserDefaults` under `volumeDefaultsKey`, falling back to
/// `defaultVolume` on a fresh install.
@Observable
final class MetronomeSettings {
    static let shared = MetronomeSettings()

    /// UserDefaults key for persisted slider position.
    static let volumeDefaultsKey = "metronome.volume"
    /// Volume used on a fresh install — audible-but-unobtrusive so the
    /// default doesn't bleed loudly into session recordings.
    static let defaultVolume: Float = 0.5

    /// 0.0 → near-inaudible, 1.0 → full. No hard-mute — 0.0 is still a
    /// tiny amount of signal so the knob never feels broken. Slider UI
    /// writes here; `MetronomeService` reads at render time (and may
    /// clamp further if a recording is in progress).
    var volume: Float {
        didSet {
            let clamped = max(0, min(1, volume))
            if clamped != volume {
                volume = clamped  // triggers didSet again; the next pass
                return            // writes once and bails.
            }
            defaults.set(clamped, forKey: Self.volumeDefaultsKey)
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults.object(forKey: Self.volumeDefaultsKey) != nil {
            let stored = defaults.float(forKey: Self.volumeDefaultsKey)
            self.volume = max(0, min(1, stored))
        } else {
            self.volume = Self.defaultVolume
        }
    }
}

/// Synthesized click-track. No bundled audio — the service generates two
/// short woodblock-like ticks at runtime: a weak click at 1200 Hz and an
/// accented click at 1800 Hz (a perfect-fifth ratio on top of the weak
/// tone for clear aural distinction). Callers drive the beat cadence —
/// `DrillScreen.startBeatPulse()` calls `playClick(atBeatIndex:grouping:)`
/// once per tick, sharing its counter with the visual metronome dots so
/// audio and UI can never drift. Volume lives on `MetronomeSettings.shared`
/// so the session-controls slider can drive it without owning an instance.
@Observable
final class MetronomeService {
    /// Maximum effective output gain while a recording is active. Clamp
    /// is applied at render time, NOT to the user-visible slider state,
    /// so the metronome returns to `userVolume` on the first beat after
    /// the recording ends.
    static let recordingCap: Float = 0.3

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var weakBuffer: AVAudioPCMBuffer?
    private var strongBuffer: AVAudioPCMBuffer?
    private var running = false

    init() {
        prepareAudioSession()
        setupEngine()
    }

    /// Pure helper — given the user-set slider value and whether a
    /// recording is active, returns the gain to apply at the mixer. Kept
    /// `static` so unit tests can exercise the clamp without spinning up
    /// an `AVAudioEngine`.
    static func effectiveGain(userVolume: Float, isRecording: Bool) -> Float {
        let bounded = max(0, min(1, userVolume))
        return isRecording ? min(bounded, recordingCap) : bounded
    }

    private func prepareAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Non-fatal; metronome will simply be silent if audio can't init.
        }
    }

    private func setupEngine() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = Self.effectiveGain(
            userVolume: MetronomeSettings.shared.volume,
            isRecording: AudioRecordingService.current?.isRecording ?? false
        )
        weakBuffer = makeClickBuffer(format: format, frequency: 1200)
        strongBuffer = makeClickBuffer(format: format, frequency: 1800)
    }

    private func makeClickBuffer(format: AVAudioFormat, frequency: Double) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let durationSeconds: Double = 0.04
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount
        guard let channel = buffer.floatChannelData?[0] else { return buffer }
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let envelope = exp(-t * 60)
            let value = sin(2 * .pi * frequency * t) * envelope
            channel[i] = Float(value) * 0.6
        }
        return buffer
    }

    /// Starts the audio engine and prepares the player node. Safe to call
    /// repeatedly; no-op if already running. Does not schedule any clicks
    /// on its own — callers drive cadence via `playClick`. `bpm` is
    /// ignored (the scheduler lives with the caller so the visual beat
    /// counter and audio click can never drift); kept only as a stable
    /// entry point for existing callsites.
    func start(bpm: Int = 120) {
        _ = bpm
        guard !running else { return }
        running = true
        do {
            if !engine.isRunning {
                try engine.start()
            }
            player.play()
        } catch {
            running = false
        }
    }

    /// Compat shim — tempo changes are now handled by the caller's pulse
    /// loop, so the service has nothing to adjust. Left in place to
    /// minimise churn at the callsite.
    func updateTempo(_ bpm: Int) {
        _ = bpm
    }

    /// Stops playback and tears down the engine.
    func stop() {
        running = false
        player.stop()
        if engine.isRunning {
            engine.stop()
        }
    }

    /// Plays one click. Strong beats get the accented buffer; everything
    /// else gets the weak buffer. Re-reads the process-wide volume each
    /// call so slider changes in `SessionControlsPanel` take effect on
    /// the very next tick without the panel needing to poke this
    /// service. While a recording is active the effective gain is
    /// clamped to `recordingCap` — the slider state itself is
    /// untouched, so the metronome returns to the user's volume on the
    /// first beat after recording ends.
    func playClick(strong: Bool) {
        guard running else { return }
        engine.mainMixerNode.outputVolume = Self.effectiveGain(
            userVolume: MetronomeSettings.shared.volume,
            isRecording: AudioRecordingService.current?.isRecording ?? false
        )
        let buffer = strong ? (strongBuffer ?? weakBuffer) : weakBuffer
        guard let buffer else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }

    /// Convenience: plays the appropriate click for a given beat index and
    /// grouping. Beat index is 0-based within the measure.
    func playClick(atBeatIndex index: Int, grouping: [Int]) {
        playClick(strong: MetronomeService.isStrongBeat(index: index, grouping: grouping))
    }

    /// Pure helper — true when `index` falls on a group-start boundary.
    /// E.g. 4/4 with grouping `[2, 2]` returns true for 0 and 2.
    static func isStrongBeat(index: Int, grouping: [Int]) -> Bool {
        let total = grouping.reduce(0, +)
        guard total > 0 else { return index == 0 }
        let wrapped = ((index % total) + total) % total
        var cursor = 0
        for group in grouping {
            if wrapped == cursor { return true }
            cursor += group
        }
        return false
    }
}
