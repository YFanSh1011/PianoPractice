import Foundation

/// Manages persistence and loading of app data
@MainActor
class DataManager: ObservableObject {
    static let shared = DataManager()

    // Published properties for reactive UI updates
    @Published var pieces: [MusicPiece] = []
    @Published var practiceLogs: [PracticeLogEntry] = []
    @Published var pieceProgress: [UUID: PieceProgress] = [:]
    @Published var savedSessions: [UUID: PracticeSession] = [:]
    @Published var barProgress: [UUID: [Int: BarProgress]] = [:]
    @Published var savedSelections: [UUID: [SavedSelection]] = [:]

    private let api: any PracticeAPIProtocol

    private init() {
        let database = AppDatabase.makeShared()
        self.api = GRDBPracticeAPI(database: database)
        Task { [weak self] in
            await self?.loadAllData()
        }
    }

    init(api: any PracticeAPIProtocol) {
        self.api = api
        Task { [weak self] in
            await self?.loadAllData()
        }
    }

    // MARK: - Loading

    func loadAllData() {
        Task {
            do {
                try await api.seedIfNeeded()
                try await migrateFromUserDefaultsIfNeeded()

                let fetchedPieces = try await api.fetchAllPieces()
                let fetchedLogs = try await api.fetchAllLogs()

                self.pieces = fetchedPieces
                self.practiceLogs = fetchedLogs

                // Load progress for all pieces
                var progressDict: [UUID: PieceProgress] = [:]
                var barProgressDict: [UUID: [Int: BarProgress]] = [:]
                var selectionsDict: [UUID: [SavedSelection]] = [:]
                var sessionsDict: [UUID: PracticeSession] = [:]

                for piece in fetchedPieces {
                    if let progress = try await api.fetchProgress(forPieceId: piece.id) {
                        progressDict[piece.id] = progress
                    }
                    let bars = try await api.fetchBarProgress(forPieceId: piece.id)
                    if !bars.isEmpty {
                        barProgressDict[piece.id] = bars
                    }
                    let selections = try await api.fetchSavedSelections(forPieceId: piece.id)
                    if !selections.isEmpty {
                        selectionsDict[piece.id] = selections
                    }
                    if let session = try await api.fetchSession(forPieceId: piece.id) {
                        sessionsDict[piece.id] = session
                    }
                }

                self.pieceProgress = progressDict
                self.barProgress = barProgressDict
                self.savedSelections = selectionsDict
                self.savedSessions = sessionsDict
            } catch {
                print("Failed to load data: \(error)")
            }
        }
    }

    // MARK: - UserDefaults Migration

    private enum LegacyKeys {
        static let pieces = "saved_pieces"
        static let practiceLogs = "practice_logs"
        static let pieceProgress = "piece_progress"
        static let savedSessions = "saved_sessions"
        static let barProgress = "bar_progress"
        static let savedSelections = "saved_selections"
        static let migrated = "legacy_data_migrated_to_sqlite"
    }

    private func migrateFromUserDefaultsIfNeeded() async throws {
        let userDefaults = UserDefaults.standard
        guard !userDefaults.bool(forKey: LegacyKeys.migrated) else { return }

        let decoder = JSONDecoder()

        // Migrate pieces
        if let data = userDefaults.data(forKey: LegacyKeys.pieces),
           let decoded = try? decoder.decode([MusicPiece].self, from: data),
           !decoded.isEmpty {
            for piece in decoded {
                try await api.createPiece(piece)
            }

            // Migrate practice logs
            if let logData = userDefaults.data(forKey: LegacyKeys.practiceLogs),
               let logs = try? decoder.decode([PracticeLogEntry].self, from: logData) {
                for log in logs {
                    try await api.createLog(log)
                }
            }

            // Migrate piece progress
            if let progressData = userDefaults.data(forKey: LegacyKeys.pieceProgress),
               let progresses = try? decoder.decode([UUID: PieceProgress].self, from: progressData) {
                for (_, progress) in progresses {
                    try await api.upsertProgress(progress)
                }
            }

            // Migrate bar progress
            if let barData = userDefaults.data(forKey: LegacyKeys.barProgress),
               let allBars = try? decoder.decode([UUID: [Int: BarProgress]].self, from: barData) {
                for (pieceId, bars) in allBars {
                    try await api.upsertBarProgress(forPieceId: pieceId, bars: bars)
                }
            }

            // Migrate saved sessions
            if let sessionData = userDefaults.data(forKey: LegacyKeys.savedSessions),
               let sessions = try? decoder.decode([UUID: PracticeSession].self, from: sessionData) {
                for (_, session) in sessions {
                    try await api.upsertSession(session)
                }
            }

            // Migrate saved selections
            if let selData = userDefaults.data(forKey: LegacyKeys.savedSelections),
               let allSelections = try? decoder.decode([UUID: [SavedSelection]].self, from: selData) {
                for (_, selections) in allSelections {
                    for selection in selections {
                        try await api.createSavedSelection(selection)
                    }
                }
            }

            // Clear legacy keys
            userDefaults.removeObject(forKey: LegacyKeys.pieces)
            userDefaults.removeObject(forKey: LegacyKeys.practiceLogs)
            userDefaults.removeObject(forKey: LegacyKeys.pieceProgress)
            userDefaults.removeObject(forKey: LegacyKeys.savedSessions)
            userDefaults.removeObject(forKey: LegacyKeys.barProgress)
            userDefaults.removeObject(forKey: LegacyKeys.savedSelections)
        }

        userDefaults.set(true, forKey: LegacyKeys.migrated)
    }

    // MARK: - Music Piece Operations

    func addPiece(_ piece: MusicPiece) {
        pieces.append(piece)

        // Initialize progress for new piece
        if let totalBars = piece.totalBars {
            initializeBarProgress(for: piece.id, totalBars: totalBars)

            let progress = PieceProgress(
                pieceId: piece.id,
                totalBars: totalBars,
                newBars: totalBars
            )
            pieceProgress[piece.id] = progress

            Task {
                try? await api.createPiece(piece)
                try? await api.upsertProgress(progress)
            }
        } else {
            Task {
                try? await api.createPiece(piece)
            }
        }
    }

    func updatePiece(_ piece: MusicPiece) {
        if let index = pieces.firstIndex(where: { $0.id == piece.id }) {
            pieces[index] = piece
            Task {
                try? await api.updatePiece(piece)
            }
        }
    }

    func deletePiece(_ piece: MusicPiece) {
        pieces.removeAll { $0.id == piece.id }
        practiceLogs.removeAll { $0.pieceId == piece.id }
        pieceProgress.removeValue(forKey: piece.id)
        barProgress.removeValue(forKey: piece.id)
        savedSelections.removeValue(forKey: piece.id)
        savedSessions.removeValue(forKey: piece.id)

        Task {
            try? await api.deletePiece(id: piece.id)
        }
    }

    func setFocusPiece(_ piece: MusicPiece) {
        // Clear focus from all pieces
        for i in 0..<pieces.count {
            pieces[i].isFocus = false
        }

        // Set focus on selected piece
        if let index = pieces.firstIndex(where: { $0.id == piece.id }) {
            pieces[index].isFocus = true
        }

        Task {
            for p in pieces {
                try? await api.updatePiece(p)
            }
        }
    }

    func updatePieceSetup(pieceId: UUID, totalBars: Int, targetBPM: Int?) {
        if let index = pieces.firstIndex(where: { $0.id == pieceId }) {
            pieces[index].totalBars = totalBars
            pieces[index].targetBPM = targetBPM

            let updatedPiece = pieces[index]

            // Initialize or update progress with new total
            let progress: PieceProgress
            if let existingProgress = pieceProgress[pieceId] {
                progress = PieceProgress(
                    pieceId: pieceId,
                    totalBars: totalBars,
                    newBars: existingProgress.newBars,
                    learningBars: existingProgress.learningBars,
                    stableBars: existingProgress.stableBars,
                    masteredBars: existingProgress.masteredBars
                )
            } else {
                progress = PieceProgress(
                    pieceId: pieceId,
                    totalBars: totalBars,
                    newBars: totalBars
                )
            }
            pieceProgress[pieceId] = progress

            Task {
                try? await api.updatePiece(updatedPiece)
                try? await api.upsertProgress(progress)
            }
        }
    }

    // MARK: - Practice Log Operations

    func addPracticeLog(_ entry: PracticeLogEntry) {
        practiceLogs.insert(entry, at: 0) // Add to beginning for newest first

        // Update last practiced date for piece
        if let index = pieces.firstIndex(where: { $0.id == entry.pieceId }) {
            pieces[index].lastPracticed = entry.date
            let updatedPiece = pieces[index]

            Task {
                try? await api.createLog(entry)
                try? await api.updatePiece(updatedPiece)
            }
        } else {
            Task {
                try? await api.createLog(entry)
            }
        }
    }

    func getLogsForPiece(_ pieceId: UUID) -> [PracticeLogEntry] {
        return practiceLogs.filter { $0.pieceId == pieceId }
    }

    // MARK: - Progress Operations

    func getProgress(for pieceId: UUID) -> PieceProgress? {
        return pieceProgress[pieceId]
    }

    func updateProgress(_ progress: PieceProgress) {
        pieceProgress[progress.pieceId] = progress
        Task {
            try? await api.upsertProgress(progress)
        }
    }

    func getBarProgress(for pieceId: UUID) -> [Int: BarProgress] {
        return barProgress[pieceId] ?? [:]
    }

    func initializeBarProgress(for pieceId: UUID, totalBars: Int) {
        if barProgress[pieceId] == nil {
            let bars = ProgressTracker.initializeProgress(totalBars: totalBars)
            barProgress[pieceId] = bars
            Task {
                try? await api.upsertBarProgress(forPieceId: pieceId, bars: bars)
            }
        }
    }

    func updateBarProgress(for pieceId: UUID, bars: [Int: BarProgress]) {
        barProgress[pieceId] = bars

        // Recalculate piece progress
        if let piece = pieces.first(where: { $0.id == pieceId }),
           let totalBars = piece.totalBars {
            let progress = ProgressTracker.calculatePieceProgress(
                pieceId: pieceId,
                barProgress: bars,
                totalBars: totalBars
            )
            updateProgress(progress)
        }

        Task {
            try? await api.upsertBarProgress(forPieceId: pieceId, bars: bars)
        }
    }

    // MARK: - Practice Session Operations

    func saveSession(_ session: PracticeSession) {
        savedSessions[session.piece.id] = session
        Task {
            try? await api.upsertSession(session)
        }
    }

    func getSession(for pieceId: UUID) -> PracticeSession? {
        return savedSessions[pieceId]
    }

    func clearSession(for pieceId: UUID) {
        savedSessions.removeValue(forKey: pieceId)
        Task {
            try? await api.deleteSession(forPieceId: pieceId)
        }
    }

    // MARK: - Saved Selection Operations

    func getSavedSelections(for pieceId: UUID) -> [SavedSelection] {
        return savedSelections[pieceId] ?? []
    }

    func addSavedSelection(_ selection: SavedSelection) {
        if savedSelections[selection.pieceId] == nil {
            savedSelections[selection.pieceId] = []
        }
        savedSelections[selection.pieceId]?.append(selection)
        Task {
            try? await api.createSavedSelection(selection)
        }
    }

    func updateSavedSelection(_ selection: SavedSelection) {
        if var selections = savedSelections[selection.pieceId],
           let index = selections.firstIndex(where: { $0.id == selection.id }) {
            selections[index] = selection
            savedSelections[selection.pieceId] = selections
            Task {
                try? await api.updateSavedSelection(selection)
            }
        }
    }

    func deleteSavedSelection(_ selection: SavedSelection) {
        savedSelections[selection.pieceId]?.removeAll { $0.id == selection.id }
        Task {
            try? await api.deleteSavedSelection(id: selection.id)
        }
    }

    func markSelectionAsUsed(_ selection: SavedSelection) {
        var updatedSelection = selection
        updatedSelection.lastUsed = Date()
        updateSavedSelection(updatedSelection)
    }
}
