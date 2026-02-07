import Foundation

/// Manages persistence and loading of app data
class DataManager: ObservableObject {
    static let shared = DataManager()

    // Published properties for reactive UI updates
    @Published var pieces: [MusicPiece] = []
    @Published var practiceLogs: [PracticeLogEntry] = []
    @Published var pieceProgress: [UUID: PieceProgress] = [:]
    @Published var savedSessions: [UUID: PracticeSession] = [:]
    @Published var barProgress: [UUID: [Int: BarProgress]] = [:]
    @Published var savedSelections: [UUID: [SavedSelection]] = [:]

    private let userDefaults = UserDefaults.standard

    // UserDefaults keys
    private enum Keys {
        static let pieces = "saved_pieces"
        static let practiceLogs = "practice_logs"
        static let pieceProgress = "piece_progress"
        static let savedSessions = "saved_sessions"
        static let barProgress = "bar_progress"
        static let savedSelections = "saved_selections"
    }

    private init() {
        loadAllData()
    }

    // MARK: - Loading

    func loadAllData() {
        loadPieces()
        loadPracticeLogs()
        loadPieceProgress()
        loadSavedSessions()
        loadBarProgress()
        loadSavedSelections()
    }

    private func loadPieces() {
        if let data = userDefaults.data(forKey: Keys.pieces),
           let decoded = try? JSONDecoder().decode([MusicPiece].self, from: data) {
            pieces = decoded
        } else {
            // First launch - use mock data
            pieces = MusicPiece.libraryPieces
            savePieces()
        }
    }

    private func loadPracticeLogs() {
        if let data = userDefaults.data(forKey: Keys.practiceLogs),
           let decoded = try? JSONDecoder().decode([PracticeLogEntry].self, from: data) {
            practiceLogs = decoded
        } else {
            // First launch - use mock data
            practiceLogs = PracticeLogEntry.mockEntries
            savePracticeLogs()
        }
    }

    private func loadPieceProgress() {
        if let data = userDefaults.data(forKey: Keys.pieceProgress),
           let decoded = try? JSONDecoder().decode([UUID: PieceProgress].self, from: data) {
            pieceProgress = decoded
        } else {
            // First launch - initialize with mock progress for Chopin piece
            pieceProgress = [
                MusicPiece.chopinNocturne.id: .chopinProgress
            ]
            savePieceProgress()
        }
    }

    private func loadSavedSessions() {
        if let data = userDefaults.data(forKey: Keys.savedSessions),
           let decoded = try? JSONDecoder().decode([UUID: PracticeSession].self, from: data) {
            savedSessions = decoded
        }
    }

    private func loadBarProgress() {
        if let data = userDefaults.data(forKey: Keys.barProgress),
           let decoded = try? JSONDecoder().decode([UUID: [Int: BarProgress]].self, from: data) {
            barProgress = decoded
        }
    }

    private func loadSavedSelections() {
        if let data = userDefaults.data(forKey: Keys.savedSelections),
           let decoded = try? JSONDecoder().decode([UUID: [SavedSelection]].self, from: data) {
            savedSelections = decoded
        } else {
            // First launch - initialize with mock selections for Chopin piece
            savedSelections = [
                SavedSelection.chopinNocturneId: SavedSelection.mockSelections
            ]
            saveSavedSelections()
        }
    }

    // MARK: - Saving

    func savePieces() {
        if let encoded = try? JSONEncoder().encode(pieces) {
            userDefaults.set(encoded, forKey: Keys.pieces)
        }
    }

    func savePracticeLogs() {
        if let encoded = try? JSONEncoder().encode(practiceLogs) {
            userDefaults.set(encoded, forKey: Keys.practiceLogs)
        }
    }

    func savePieceProgress() {
        if let encoded = try? JSONEncoder().encode(pieceProgress) {
            userDefaults.set(encoded, forKey: Keys.pieceProgress)
        }
    }

    func saveSavedSessions() {
        if let encoded = try? JSONEncoder().encode(savedSessions) {
            userDefaults.set(encoded, forKey: Keys.savedSessions)
        }
    }

    func saveBarProgress() {
        if let encoded = try? JSONEncoder().encode(barProgress) {
            userDefaults.set(encoded, forKey: Keys.barProgress)
        }
    }

    func saveSavedSelections() {
        if let encoded = try? JSONEncoder().encode(savedSelections) {
            userDefaults.set(encoded, forKey: Keys.savedSelections)
        }
    }

    // MARK: - Music Piece Operations

    func addPiece(_ piece: MusicPiece) {
        pieces.append(piece)
        savePieces()

        // Initialize progress for new piece
        if let totalBars = piece.totalBars {
            initializeBarProgress(for: piece.id, totalBars: totalBars)

            pieceProgress[piece.id] = PieceProgress(
                pieceId: piece.id,
                totalBars: totalBars,
                newBars: totalBars
            )
            savePieceProgress()
        }
    }

    func updatePiece(_ piece: MusicPiece) {
        if let index = pieces.firstIndex(where: { $0.id == piece.id }) {
            pieces[index] = piece
            savePieces()
        }
    }

    func deletePiece(_ piece: MusicPiece) {
        pieces.removeAll { $0.id == piece.id }
        practiceLogs.removeAll { $0.pieceId == piece.id }
        pieceProgress.removeValue(forKey: piece.id)

        savePieces()
        savePracticeLogs()
        savePieceProgress()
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

        savePieces()
    }

    func updatePieceSetup(pieceId: UUID, totalBars: Int, targetBPM: Int?) {
        if let index = pieces.firstIndex(where: { $0.id == pieceId }) {
            pieces[index].totalBars = totalBars
            pieces[index].targetBPM = targetBPM
            savePieces()

            // Initialize or update progress with new total
            if let existingProgress = pieceProgress[pieceId] {
                pieceProgress[pieceId] = PieceProgress(
                    pieceId: pieceId,
                    totalBars: totalBars,
                    newBars: existingProgress.newBars,
                    learningBars: existingProgress.learningBars,
                    stableBars: existingProgress.stableBars,
                    masteredBars: existingProgress.masteredBars
                )
            } else {
                pieceProgress[pieceId] = PieceProgress(
                    pieceId: pieceId,
                    totalBars: totalBars,
                    newBars: totalBars
                )
            }
            savePieceProgress()
        }
    }

    // MARK: - Practice Log Operations

    func addPracticeLog(_ entry: PracticeLogEntry) {
        practiceLogs.insert(entry, at: 0) // Add to beginning for newest first
        savePracticeLogs()

        // Update last practiced date for piece
        if let index = pieces.firstIndex(where: { $0.id == entry.pieceId }) {
            pieces[index].lastPracticed = entry.date
            savePieces()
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
        savePieceProgress()
    }

    func getBarProgress(for pieceId: UUID) -> [Int: BarProgress] {
        return barProgress[pieceId] ?? [:]
    }

    func initializeBarProgress(for pieceId: UUID, totalBars: Int) {
        if barProgress[pieceId] == nil {
            barProgress[pieceId] = ProgressTracker.initializeProgress(totalBars: totalBars)
            saveBarProgress()
        }
    }

    func updateBarProgress(for pieceId: UUID, bars: [Int: BarProgress]) {
        barProgress[pieceId] = bars
        saveBarProgress()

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
    }

    // MARK: - Practice Session Operations

    func saveSession(_ session: PracticeSession) {
        savedSessions[session.piece.id] = session
        saveSavedSessions()
    }

    func getSession(for pieceId: UUID) -> PracticeSession? {
        return savedSessions[pieceId]
    }

    func clearSession(for pieceId: UUID) {
        savedSessions.removeValue(forKey: pieceId)
        saveSavedSessions()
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
        saveSavedSelections()
    }

    func updateSavedSelection(_ selection: SavedSelection) {
        if var selections = savedSelections[selection.pieceId],
           let index = selections.firstIndex(where: { $0.id == selection.id }) {
            selections[index] = selection
            savedSelections[selection.pieceId] = selections
            saveSavedSelections()
        }
    }

    func deleteSavedSelection(_ selection: SavedSelection) {
        savedSelections[selection.pieceId]?.removeAll { $0.id == selection.id }
        saveSavedSelections()
    }

    func markSelectionAsUsed(_ selection: SavedSelection) {
        var updatedSelection = selection
        updatedSelection.lastUsed = Date()
        updateSavedSelection(updatedSelection)
    }
}
