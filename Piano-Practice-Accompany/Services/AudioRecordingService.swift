import Foundation
import AVFoundation
import Observation
import UIKit

/// Owns the AVAudioRecorder lifecycle for session recordings. Single
/// instance lives on AppState. Publishes state so views can show the
/// "● REC" indicator. Handles interruption and app-backgrounding by
/// stopping cleanly with the appropriate end reason — recording is a
/// single contiguous artifact or nothing, per §5 of the addendum.
@Observable
final class AudioRecordingService: NSObject {

    enum State: Equatable {
        case idle
        case recording(sessionId: UUID, startedAt: Date)
    }

    private(set) var state: State = .idle

    /// Fired after the recorder has stopped (either normally, via
    /// interruption, or storage-low). AppState uses this to persist the
    /// final AudioRecording onto the owning Session.
    var onStopped: ((AudioRecording, UUID) -> Void)?

    /// Fired when recording was auto-stopped for reasons the user should
    /// see (interruption, background, low storage). Used to surface a
    /// non-blocking alert.
    var onAutoStopped: ((RecordingEndReason) -> Void)?

    private var recorder: AVAudioRecorder?
    private var storageCheckTask: Task<Void, Never>?

    // MARK: - Static permission + storage helpers

    /// Start threshold — don't let a user enable recording when the device
    /// is this close to full.
    static let startSpaceThreshold: Int64 = 500_000_000
    /// Mid-session threshold — stop recording when we drop below this.
    static let midSessionSpaceThreshold: Int64 = 100_000_000

    static var currentPermission: AVAudioSession.RecordPermission {
        AVAudioSession.sharedInstance().recordPermission
    }

    static func requestPermission() async -> Bool {
        await withCheckedContinuation { cont in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                cont.resume(returning: granted)
            }
        }
    }

    static func freeSpaceBytes() -> Int64 {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = values.volumeAvailableCapacityForImportantUsage {
            return capacity
        }
        return 0
    }

    static var hasStartSpace: Bool {
        freeSpaceBytes() >= startSpaceThreshold
    }

    /// Weak pointer to the active service instance so siblings that don't
    /// own one (e.g. `MetronomeService`, which is constructed ad-hoc by
    /// transient views) can react to `isRecording` without dependency
    /// injection. AppState creates one instance at app start, which
    /// registers itself here and deregisters on deinit.
    static weak var current: AudioRecordingService?

    override init() {
        super.init()
        if AudioRecordingService.current == nil {
            AudioRecordingService.current = self
        }
        registerNotifications()
    }

    deinit {
        if AudioRecordingService.current === self {
            AudioRecordingService.current = nil
        }
        NotificationCenter.default.removeObserver(self)
    }

    private func registerNotifications() {
        let nc = NotificationCenter.default
        nc.addObserver(self,
                       selector: #selector(handleInterruption(_:)),
                       name: AVAudioSession.interruptionNotification,
                       object: nil)
        nc.addObserver(self,
                       selector: #selector(handleAppDidEnterBackground),
                       name: UIApplication.didEnterBackgroundNotification,
                       object: nil)
        nc.addObserver(self,
                       selector: #selector(handleRouteChange(_:)),
                       name: AVAudioSession.routeChangeNotification,
                       object: nil)
    }

    // MARK: - Public

    var isRecording: Bool {
        if case .recording = state { return true }
        return false
    }

    var currentSessionId: UUID? {
        if case .recording(let id, _) = state { return id }
        return nil
    }

    /// Start a new recording for the given session. Returns an initial
    /// AudioRecording (endedAt=nil) on success. Caller should attach it to
    /// the session and update when `onStopped` fires.
    @discardableResult
    func start(sessionId: UUID) -> AudioRecording? {
        guard case .idle = state else { return nil }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord,
                                    mode: .default,
                                    options: [.defaultToSpeaker])
            try session.setActive(true)
        } catch {
            return nil
        }

        let url = AudioRecording.fileURL(for: sessionId)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 128_000,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]

        do {
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.delegate = self
            guard rec.prepareToRecord(), rec.record() else {
                try? restorePlaybackSession()
                return nil
            }
            recorder = rec
        } catch {
            try? restorePlaybackSession()
            return nil
        }

        let startedAt = Date()
        state = .recording(sessionId: sessionId, startedAt: startedAt)

        // Periodic storage check — stop with .storageLow if we drop too low.
        storageCheckTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                if Task.isCancelled { return }
                if Self.freeSpaceBytes() < Self.midSessionSpaceThreshold {
                    await MainActor.run {
                        self?.stop(reason: .storageLow, autoTriggered: true)
                    }
                    return
                }
            }
        }

        return AudioRecording(
            startedAt: startedAt,
            endedAt: nil,
            durationSeconds: 0,
            endReason: .sessionEnded  // placeholder; updated at stop
        )
    }

    @discardableResult
    func stop(reason: RecordingEndReason) -> AudioRecording? {
        stop(reason: reason, autoTriggered: false)
    }

    @discardableResult
    private func stop(reason: RecordingEndReason, autoTriggered: Bool) -> AudioRecording? {
        guard case .recording(let sessionId, let startedAt) = state else { return nil }

        recorder?.stop()
        recorder = nil
        storageCheckTask?.cancel()
        storageCheckTask = nil
        state = .idle

        let endedAt = Date()
        let duration = max(0, endedAt.timeIntervalSince(startedAt))

        try? restorePlaybackSession()

        let recording = AudioRecording(
            startedAt: startedAt,
            endedAt: endedAt,
            durationSeconds: duration,
            endReason: reason
        )
        onStopped?(recording, sessionId)
        if autoTriggered {
            onAutoStopped?(reason)
        }
        return recording
    }

    private func restorePlaybackSession() throws {
        try AVAudioSession.sharedInstance().setCategory(.playback,
                                                       mode: .default,
                                                       options: [.mixWithOthers])
    }

    // MARK: - Notifications

    @objc private func handleInterruption(_ note: Notification) {
        guard let userInfo = note.userInfo,
              let rawType = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
        if type == .began {
            stop(reason: .interrupted, autoTriggered: true)
        }
    }

    @objc private func handleAppDidEnterBackground() {
        if case .recording = state {
            stop(reason: .appBackgrounded, autoTriggered: true)
        }
    }

    @objc private func handleRouteChange(_ note: Notification) {
        guard let userInfo = note.userInfo,
              let rawReason = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason) else { return }
        // We treat an old-device-unavailable route change (e.g., headphones
        // yanked) as an interruption — safer than silently switching paths.
        if reason == .oldDeviceUnavailable, case .recording = state {
            stop(reason: .interrupted, autoTriggered: true)
        }
    }
}

extension AudioRecordingService: AVAudioRecorderDelegate {
    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        // Only called if system ends recording (e.g., interruption). Normal
        // stops are handled by `stop(reason:)` above. If recording failed,
        // treat as interruption.
        guard !flag else { return }
        if case .recording = state {
            stop(reason: .interrupted, autoTriggered: true)
        }
    }

    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        if case .recording = state {
            stop(reason: .interrupted, autoTriggered: true)
        }
    }
}
