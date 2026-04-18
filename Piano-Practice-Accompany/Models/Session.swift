import Foundation

struct Session: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var pieceId: UUID
    var startedAt: Date
    var endedAt: Date?
    var moduleIds: [UUID] = []
    var attemptIds: [UUID] = []
    var note: String?
    /// Nil if recording wasn't enabled or never started. Present from the
    /// moment AVAudioRecorder reports success, updated on stop.
    var audioRecording: AudioRecording?

    var durationSeconds: Int? {
        guard let endedAt else { return nil }
        return Int(endedAt.timeIntervalSince(startedAt))
    }

    // MARK: - Codable: accept v1 (pieceIds[]) or v2 (pieceId).

    enum CodingKeys: String, CodingKey {
        case id, pieceId, pieceIds, startedAt, endedAt, moduleIds, attemptIds, note, audioRecording
    }

    init(id: UUID = UUID(),
         pieceId: UUID,
         startedAt: Date,
         endedAt: Date? = nil,
         moduleIds: [UUID] = [],
         attemptIds: [UUID] = [],
         note: String? = nil,
         audioRecording: AudioRecording? = nil) {
        self.id = id
        self.pieceId = pieceId
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.moduleIds = moduleIds
        self.attemptIds = attemptIds
        self.note = note
        self.audioRecording = audioRecording
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        if let single = try c.decodeIfPresent(UUID.self, forKey: .pieceId) {
            self.pieceId = single
        } else if let list = try c.decodeIfPresent([UUID].self, forKey: .pieceIds),
                  let first = list.first {
            self.pieceId = first
        } else {
            self.pieceId = UUID()
        }
        self.startedAt = try c.decode(Date.self, forKey: .startedAt)
        self.endedAt = try c.decodeIfPresent(Date.self, forKey: .endedAt)
        self.moduleIds = try c.decodeIfPresent([UUID].self, forKey: .moduleIds) ?? []
        self.attemptIds = try c.decodeIfPresent([UUID].self, forKey: .attemptIds) ?? []
        self.note = try c.decodeIfPresent(String.self, forKey: .note)
        self.audioRecording = try c.decodeIfPresent(AudioRecording.self, forKey: .audioRecording)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(pieceId, forKey: .pieceId)
        try c.encode(startedAt, forKey: .startedAt)
        try c.encodeIfPresent(endedAt, forKey: .endedAt)
        try c.encode(moduleIds, forKey: .moduleIds)
        try c.encode(attemptIds, forKey: .attemptIds)
        try c.encodeIfPresent(note, forKey: .note)
        try c.encodeIfPresent(audioRecording, forKey: .audioRecording)
    }
}
