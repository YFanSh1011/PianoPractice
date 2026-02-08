import Foundation

protocol PracticeAPIProtocol: Sendable {
    // Pieces
    func fetchAllPieces() async throws -> [MusicPiece]
    func createPiece(_ piece: MusicPiece) async throws
    func updatePiece(_ piece: MusicPiece) async throws
    func deletePiece(id: UUID) async throws

    // Practice Logs
    func fetchAllLogs() async throws -> [PracticeLogEntry]
    func fetchLogs(forPieceId: UUID) async throws -> [PracticeLogEntry]
    func createLog(_ entry: PracticeLogEntry) async throws

    // Piece Progress
    func fetchProgress(forPieceId: UUID) async throws -> PieceProgress?
    func upsertProgress(_ progress: PieceProgress) async throws

    // Bar Progress
    func fetchBarProgress(forPieceId: UUID) async throws -> [Int: BarProgress]
    func upsertBarProgress(forPieceId: UUID, bars: [Int: BarProgress]) async throws

    // Sessions
    func fetchSession(forPieceId: UUID) async throws -> PracticeSession?
    func upsertSession(_ session: PracticeSession) async throws
    func deleteSession(forPieceId: UUID) async throws

    // Saved Selections
    func fetchSavedSelections(forPieceId: UUID) async throws -> [SavedSelection]
    func createSavedSelection(_ selection: SavedSelection) async throws
    func updateSavedSelection(_ selection: SavedSelection) async throws
    func deleteSavedSelection(id: UUID) async throws

    // Seeding
    func seedIfNeeded() async throws
}
