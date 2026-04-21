import Foundation
import AVFoundation
import Observation

/// Plays back a session's audio file, bounded to an optional slice end.
/// Used only in the review surface — one instance per review view.
@Observable
final class AudioPlaybackService: NSObject {

    enum PlaybackState {
        case idle
        case playing
        case paused
    }

    private(set) var state: PlaybackState = .idle
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var loadedURL: URL?

    private var player: AVAudioPlayer?
    private var tickTask: Task<Void, Never>?
    private var sliceEnd: TimeInterval?
    /// Position we last requested the player seek to. The tick task must
    /// not publish a `currentTime` lower than this until the player's
    /// own `currentTime` has caught up — otherwise a stale `0` from
    /// AVAudioPlayer (which can linger a tick or two after assigning
    /// `currentTime`) would flash the UI back to the top. See §6 of the
    /// review-dashboard spec (reset-to-top bug).
    private var lastSeekTarget: TimeInterval = 0

    /// Load a file; safe to call repeatedly. Resets state.
    func load(url: URL) {
        stop()
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.delegate = self
            p.prepareToPlay()
            player = p
            loadedURL = url
            duration = p.duration
            currentTime = 0
            lastSeekTarget = 0
            state = .idle
        } catch {
            player = nil
            loadedURL = nil
            duration = 0
            currentTime = 0
            lastSeekTarget = 0
            state = .idle
        }
    }

    /// Play from `start` for the duration up to `end` (exclusive). Passing
    /// nil for `end` plays to the end of the file.
    func play(from start: TimeInterval, until end: TimeInterval? = nil) {
        guard let player else { return }
        let safeStart = max(0, min(start, player.duration))
        player.currentTime = safeStart
        sliceEnd = end.map { max(safeStart, min($0, player.duration)) }
        // Pre-seed the published currentTime with the seek target BEFORE
        // starting the tick task. If the tick task's first poll of
        // `player.currentTime` reports a stale `0` (before the seek has
        // landed inside AVAudioPlayer), the gate in startTicking() will
        // reject that reading and the UI will stay at safeStart — no
        // momentary flash to 0:00.
        lastSeekTarget = safeStart
        currentTime = safeStart
        if player.play() {
            state = .playing
            startTicking()
        }
    }

    /// Seek to an absolute offset without changing play state. Used by
    /// the draggable scrubber and by tap-seek-while-paused. If `slice`
    /// is passed it replaces the current slice-end boundary (tapping a
    /// module band passes the band's end; a free drag passes nil to
    /// clear the slice so playback can run past the old boundary).
    func seek(to offset: TimeInterval, slice: TimeInterval?? = nil) {
        guard let player else { return }
        let safeOffset = max(0, min(offset, player.duration))
        player.currentTime = safeOffset
        lastSeekTarget = safeOffset
        currentTime = safeOffset
        // Double-optional so callers can distinguish "don't touch slice"
        // (nil) from "clear slice" (.some(nil)) from "set slice to X"
        // (.some(.some(X))).
        if case .some(let newSlice) = slice {
            if let newSlice {
                sliceEnd = max(safeOffset, min(newSlice, player.duration))
            } else {
                sliceEnd = nil
            }
        }
    }

    /// Clear (or replace) the slice-end boundary without touching the
    /// playhead. Used when the "continue past module" toggle flips while
    /// playing, and while the user is drag-scrubbing.
    func setSliceEnd(_ end: TimeInterval?) {
        guard let player else { return }
        if let end {
            sliceEnd = max(player.currentTime, min(end, player.duration))
        } else {
            sliceEnd = nil
        }
    }

    func pause() {
        guard state == .playing, let player else { return }
        player.pause()
        state = .paused
        tickTask?.cancel()
        tickTask = nil
    }

    func resume() {
        guard state == .paused, let player else { return }
        if player.play() {
            state = .playing
            startTicking()
        }
    }

    func stop() {
        player?.stop()
        player?.currentTime = 0
        tickTask?.cancel()
        tickTask = nil
        sliceEnd = nil
        currentTime = 0
        lastSeekTarget = 0
        state = .idle
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, let player = self.player else { return }
                let playerTime = player.currentTime
                let target = self.lastSeekTarget
                // Gate: reject readings that are below the most recently
                // requested seek target (with a 50 ms tolerance for the
                // normal case where the player is running just ahead of
                // the target). This kills the reset-to-top bug — if
                // AVAudioPlayer briefly returns 0 after we set
                // `currentTime`, we keep publishing the target instead.
                if playerTime + 0.05 < target {
                    self.currentTime = target
                } else {
                    self.currentTime = playerTime
                }
                if let end = self.sliceEnd, playerTime >= end {
                    player.pause()
                    self.state = .paused
                    return
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }
}

extension AudioPlaybackService: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        state = .idle
        tickTask?.cancel()
        tickTask = nil
        sliceEnd = nil
    }
}
