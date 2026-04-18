import Foundation
import Observation

struct PersistedData: Codable {
    var version: Int = 1
    var pieces: [Piece]
    var segments: [Segment]
    var sessions: [Session]
    var attempts: [Attempt]
}

@Observable
final class AppState {
    var pieces: [Piece] = []
    var segments: [Segment] = []
    var sessions: [Session] = []
    var attempts: [Attempt] = []

    // Transient — not persisted
    var currentSession: Session?
    var currentDrill: DrillState?
    var currentRecommendation: SessionRecommendation?
    var drillQueue: [UUID] = []
    var drillIndex: Int = 0

    // UI state — not persisted
    var selectedPieceId: UUID?
    var segmentationModeActive: Bool = false
    /// Set when the user has explicitly asked the next drawn rectangle to
    /// extend an existing segment (via the "+ Add region" button on the
    /// toast). Reset back to nil after that single rectangle is drawn.
    var activeExtensionSegmentId: UUID?
    /// Describes the most recent draw action so the toast can show its name
    /// and undo it. Cleared when segmentation mode exits.
    var lastDrawnAction: LastDrawnAction?

    private let persistence = PersistenceService()
    private var saveTask: Task<Void, Never>?

    init(skipLoad: Bool = false) {
        if !skipLoad {
            load()
        }
    }

    // MARK: - Pieces

    func addPiece(_ piece: Piece) {
        pieces.append(piece)
        scheduleSave()
    }

    func updatePiece(_ piece: Piece) {
        if let idx = pieces.firstIndex(where: { $0.id == piece.id }) {
            pieces[idx] = piece
            scheduleSave()
        }
    }

    func deletePiece(id: UUID) {
        pieces.removeAll { $0.id == id }
        let removedSegmentIds = Set(segments.filter { $0.pieceId == id }.map { $0.id })
        segments.removeAll { $0.pieceId == id }
        attempts.removeAll { removedSegmentIds.contains($0.segmentId) }
        for i in sessions.indices {
            sessions[i].pieceIds.removeAll { $0 == id }
            sessions[i].attemptIds.removeAll { aid in
                !attempts.contains(where: { $0.id == aid })
            }
        }
        scheduleSave()
    }

    func piece(for id: UUID) -> Piece? {
        pieces.first(where: { $0.id == id })
    }

    // MARK: - Segments

    func addSegment(_ segment: Segment) {
        segments.append(segment)
        scheduleSave()
    }

    func updateSegment(_ segment: Segment) {
        if let idx = segments.firstIndex(where: { $0.id == segment.id }) {
            segments[idx] = segment
            scheduleSave()
        }
    }

    func deleteSegment(id: UUID) {
        // If this segment is a child of a merged segment, unlink.
        for i in segments.indices {
            if var children = segments[i].childSegmentIds, children.contains(id) {
                children.removeAll { $0 == id }
                segments[i].childSegmentIds = children.isEmpty ? nil : children
            }
        }
        segments.removeAll { $0.id == id }
        attempts.removeAll { $0.segmentId == id }
        scheduleSave()
    }

    func segments(for pieceId: UUID) -> [Segment] {
        segments.filter { $0.pieceId == pieceId }
    }

    func segment(for id: UUID) -> Segment? {
        segments.first(where: { $0.id == id })
    }

    func childrenOfMergedSegments(pieceId: UUID) -> Set<UUID> {
        var result = Set<UUID>()
        for seg in segments where seg.pieceId == pieceId && seg.kind == .merged {
            if let children = seg.childSegmentIds {
                for c in children { result.insert(c) }
            }
        }
        return result
    }

    // MARK: - Sessions + attempts

    func addSession(_ session: Session) {
        sessions.append(session)
        scheduleSave()
    }

    func updateSession(_ session: Session) {
        if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[idx] = session
            scheduleSave()
        }
    }

    func addAttempt(_ attempt: Attempt) {
        attempts.append(attempt)
        // Attach to its session
        if let sIdx = sessions.firstIndex(where: { $0.id == attempt.sessionId }) {
            if !sessions[sIdx].attemptIds.contains(attempt.id) {
                sessions[sIdx].attemptIds.append(attempt.id)
            }
            // Ensure piece id is tracked on session
            if let seg = segment(for: attempt.segmentId),
               !sessions[sIdx].pieceIds.contains(seg.pieceId) {
                sessions[sIdx].pieceIds.append(seg.pieceId)
            }
        }
        // Update segment's lastPracticedAt
        if let sIdx = segments.firstIndex(where: { $0.id == attempt.segmentId }) {
            segments[sIdx].lastPracticedAt = attempt.startedAt
        }
        // Update piece's lastPracticedAt
        if let seg = segment(for: attempt.segmentId),
           let pIdx = pieces.firstIndex(where: { $0.id == seg.pieceId }) {
            pieces[pIdx].lastPracticedAt = attempt.startedAt
        }
        scheduleSave()
    }

    func attempts(for segmentId: UUID) -> [Attempt] {
        attempts.filter { $0.segmentId == segmentId }.sorted { $0.startedAt < $1.startedAt }
    }

    func attemptsInSession(_ sessionId: UUID) -> [Attempt] {
        attempts.filter { $0.sessionId == sessionId }
    }

    // MARK: - Persistence

    func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return }
            await self?.saveNow()
        }
    }

    @MainActor
    func saveNow() {
        let data = PersistedData(
            version: 1,
            pieces: pieces,
            segments: segments,
            sessions: sessions,
            attempts: attempts
        )
        try? persistence.save(data)
    }

    func load() {
        guard let data = try? persistence.load() else { return }
        pieces = data.pieces
        segments = data.segments
        sessions = data.sessions
        attempts = data.attempts
    }

    func resetAllData() {
        pieces.removeAll()
        segments.removeAll()
        sessions.removeAll()
        attempts.removeAll()
        try? persistence.deleteAll()
    }
}
