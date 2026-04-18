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
            state = .idle
        } catch {
            player = nil
            loadedURL = nil
            duration = 0
            currentTime = 0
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
        if player.play() {
            state = .playing
            startTicking()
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
        state = .idle
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, let player = self.player else { return }
                self.currentTime = player.currentTime
                if let end = self.sliceEnd, player.currentTime >= end {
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
