import Foundation

enum RecordingEndReason: String, Codable {
    case sessionEnded
    case appBackgrounded
    case interrupted
    case storageLow
    case userDeleted
}

/// Metadata for the audio artifact captured during a session. The audio
/// file itself lives at `AudioRecording.fileURL(for: sessionId)` — we
/// don't persist the URL because absolute paths can change across app
/// installs, and the sessionId already uniquely identifies the file.
///
/// If `endReason == .userDeleted` the file has been removed by the user;
/// the record stays so review UI can distinguish "never recorded" from
/// "recording was deleted."
struct AudioRecording: Codable, Hashable {
    var startedAt: Date
    var endedAt: Date?
    var durationSeconds: Double
    var endReason: RecordingEndReason
}

extension AudioRecording {
    static var recordingsDirectory: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("recordings", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func fileURL(for sessionId: UUID) -> URL {
        recordingsDirectory.appendingPathComponent("\(sessionId.uuidString).m4a")
    }

    /// True if the file is still on disk and we haven't marked it as deleted.
    static func fileExists(for sessionId: UUID, recording: AudioRecording?) -> Bool {
        guard let recording else { return false }
        if recording.endReason == .userDeleted { return false }
        return FileManager.default.fileExists(atPath: fileURL(for: sessionId).path)
    }

    static func fileSize(for sessionId: UUID) -> Int64 {
        let url = fileURL(for: sessionId)
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
    }
}
