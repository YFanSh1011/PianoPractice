import Foundation
import Observation

// MARK: - Persisted schema

struct PersistedData: Codable {
    var version: Int
    var pieces: [Piece]
    var segments: [Segment]
    var sessions: [Session]
    var sessionModules: [SessionModule]
    var attempts: [Attempt]

    init(version: Int = 2,
         pieces: [Piece] = [],
         segments: [Segment] = [],
         sessions: [Session] = [],
         sessionModules: [SessionModule] = [],
         attempts: [Attempt] = []) {
        self.version = version
        self.pieces = pieces
        self.segments = segments
        self.sessions = sessions
        self.sessionModules = sessionModules
        self.attempts = attempts
    }

    enum CodingKeys: String, CodingKey {
        case version, pieces, segments, sessions, sessionModules, attempts
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        self.pieces = try c.decodeIfPresent([Piece].self, forKey: .pieces) ?? []
        self.segments = try c.decodeIfPresent([Segment].self, forKey: .segments) ?? []
        self.sessions = try c.decodeIfPresent([Session].self, forKey: .sessions) ?? []
        self.sessionModules = try c.decodeIfPresent([SessionModule].self, forKey: .sessionModules) ?? []
        self.attempts = try c.decodeIfPresent([Attempt].self, forKey: .attempts) ?? []
    }
}

// MARK: - Presentation enum

enum ActiveCover: Identifiable, Equatable {
    case drill
    case runThrough
    case summary(sessionId: UUID)

    var id: String {
        switch self {
        case .drill: return "drill"
        case .runThrough: return "runThrough"
        case .summary(let id): return "summary-\(id.uuidString)"
        }
    }
}

@Observable
final class AppState {
    var pieces: [Piece] = []
    var segments: [Segment] = []
    var sessions: [Session] = []
    var sessionModules: [SessionModule] = []
    var attempts: [Attempt] = []

    // Session state — transient
    var currentSessionId: UUID?
    var currentModuleId: UUID?
    var currentDrill: DrillState?
    var drillQueue: [UUID] = []
    var drillIndex: Int = 0
    var activeCover: ActiveCover?
    var showEndOfRecsPrompt: Bool = false

    // UI state — not persisted
    var selectedPieceId: UUID?
    /// Set while the user is in the explicit Edit surface for a piece.
    /// When non-nil and equal to selectedPieceId, PieceDetailView renders
    /// the segmentation UI. Clearing it returns to Dashboard.
    var editingPieceId: UUID?
    var segmentationModeActive: Bool = false
    var segmentationReturnKind: ModuleKind?  // module to return to after Done
    var activeExtensionSegmentId: UUID?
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
        // Remove sessions/modules tied to this piece (v1 piece-scoped model).
        let removedSessionIds = Set(sessions.filter { $0.pieceId == id }.map { $0.id })
        sessions.removeAll { removedSessionIds.contains($0.id) }
        sessionModules.removeAll { removedSessionIds.contains($0.sessionId) }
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

    // MARK: - Session helpers

    var currentSession: Session? {
        guard let id = currentSessionId else { return nil }
        return sessions.first(where: { $0.id == id })
    }

    var currentModule: SessionModule? {
        guard let id = currentModuleId else { return nil }
        return sessionModules.first(where: { $0.id == id })
    }

    func session(for id: UUID) -> Session? {
        sessions.first(where: { $0.id == id })
    }

    func modules(for sessionId: UUID) -> [SessionModule] {
        sessionModules.filter { $0.sessionId == sessionId }
            .sorted { $0.startedAt < $1.startedAt }
    }

    func attempts(for segmentId: UUID) -> [Attempt] {
        attempts.filter { $0.segmentId == segmentId }.sorted { $0.startedAt < $1.startedAt }
    }

    func attemptsInSession(_ sessionId: UUID) -> [Attempt] {
        attempts.filter { $0.sessionId == sessionId }
    }

    func attemptsInModule(_ moduleId: UUID) -> [Attempt] {
        attempts.filter { $0.moduleId == moduleId }
    }

    // MARK: - Session lifecycle

    @discardableResult
    func startSession(pieceId: UUID, initialKind: ModuleKind) -> UUID {
        let now = Date()
        let session = Session(pieceId: pieceId, startedAt: now)
        sessions.append(session)
        let module = SessionModule(sessionId: session.id,
                                   kind: initialKind,
                                   startedAt: now)
        sessionModules.append(module)
        // Link module to session.
        if let sIdx = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[sIdx].moduleIds = [module.id]
        }
        currentSessionId = session.id
        currentModuleId = module.id
        scheduleSave()
        return session.id
    }

    func switchModule(to newKind: ModuleKind, contextSegmentIds: [UUID] = []) {
        guard let sessionId = currentSessionId else { return }
        let now = Date()
        if let mIdx = sessionModules.firstIndex(where: { $0.id == currentModuleId }) {
            sessionModules[mIdx].endedAt = now
        }
        let newModule = SessionModule(
            sessionId: sessionId,
            kind: newKind,
            startedAt: now,
            contextSegmentIds: contextSegmentIds
        )
        sessionModules.append(newModule)
        if let sIdx = sessions.firstIndex(where: { $0.id == sessionId }) {
            sessions[sIdx].moduleIds.append(newModule.id)
        }
        currentModuleId = newModule.id
        scheduleSave()
    }

    func setRunThroughResult(_ result: AttemptResult) {
        guard let id = currentModuleId,
              let idx = sessionModules.firstIndex(where: { $0.id == id }) else { return }
        sessionModules[idx].runThroughResult = result
        scheduleSave()
    }

    func endSession(note: String? = nil) -> UUID? {
        guard let sessionId = currentSessionId else { return nil }
        let now = Date()
        if let mIdx = sessionModules.firstIndex(where: { $0.id == currentModuleId }) {
            sessionModules[mIdx].endedAt = now
        }
        if let sIdx = sessions.firstIndex(where: { $0.id == sessionId }) {
            sessions[sIdx].endedAt = now
            if let note, !note.isEmpty {
                sessions[sIdx].note = note
            }
        }
        currentSessionId = nil
        currentModuleId = nil
        currentDrill = nil
        drillQueue = []
        drillIndex = 0
        scheduleSave()
        return sessionId
    }

    func updateSessionNote(sessionId: UUID, note: String?) {
        guard let idx = sessions.firstIndex(where: { $0.id == sessionId }) else { return }
        sessions[idx].note = note?.isEmpty == true ? nil : note
        scheduleSave()
    }

    // MARK: - Attempts

    func addAttempt(_ attempt: Attempt) {
        var a = attempt
        if a.moduleId == nil {
            a.moduleId = currentModuleId
        }
        attempts.append(a)
        if let sIdx = sessions.firstIndex(where: { $0.id == a.sessionId }) {
            if !sessions[sIdx].attemptIds.contains(a.id) {
                sessions[sIdx].attemptIds.append(a.id)
            }
        }
        if let mid = a.moduleId,
           let mIdx = sessionModules.firstIndex(where: { $0.id == mid }) {
            if !sessionModules[mIdx].attemptIds.contains(a.id) {
                sessionModules[mIdx].attemptIds.append(a.id)
            }
        }
        if let sIdx = segments.firstIndex(where: { $0.id == a.segmentId }) {
            segments[sIdx].lastPracticedAt = a.startedAt
        }
        if let seg = segment(for: a.segmentId),
           let pIdx = pieces.firstIndex(where: { $0.id == seg.pieceId }) {
            pieces[pIdx].lastPracticedAt = a.startedAt
        }
        scheduleSave()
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
            version: 2,
            pieces: pieces,
            segments: segments,
            sessions: sessions,
            sessionModules: sessionModules,
            attempts: attempts
        )
        try? persistence.save(data)
    }

    func load() {
        guard let data = try? persistence.load() else { return }
        pieces = data.pieces
        segments = data.segments
        sessions = data.sessions
        sessionModules = data.sessionModules
        attempts = data.attempts
        if data.version < 2 {
            migrateV1ToV2()
        }
    }

    /// For each session with no modules, synthesize a single guidedPractice
    /// module covering its full duration, and retag its attempts to that
    /// module. Preserves all legacy data.
    private func migrateV1ToV2() {
        for i in sessions.indices {
            if !sessions[i].moduleIds.isEmpty { continue }
            let session = sessions[i]
            let syntheticStart = session.startedAt
            let syntheticEnd = session.endedAt ?? syntheticStart
            let syntheticModule = SessionModule(
                sessionId: session.id,
                kind: .guidedPractice,
                startedAt: syntheticStart,
                endedAt: syntheticEnd
            )
            let attemptIds = attempts.filter { $0.sessionId == session.id }.map { $0.id }
            var populated = syntheticModule
            populated.attemptIds = attemptIds
            sessionModules.append(populated)
            sessions[i].moduleIds = [populated.id]
            for aIdx in attempts.indices where attempts[aIdx].sessionId == session.id {
                attempts[aIdx].moduleId = populated.id
            }
        }
        scheduleSave()
    }

    func resetAllData() {
        pieces.removeAll()
        segments.removeAll()
        sessions.removeAll()
        sessionModules.removeAll()
        attempts.removeAll()
        currentSessionId = nil
        currentModuleId = nil
        currentDrill = nil
        try? persistence.deleteAll()
    }
}
