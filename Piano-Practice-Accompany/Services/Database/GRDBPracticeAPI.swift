import Foundation
import GRDB
import CoreGraphics

final class GRDBPracticeAPI: PracticeAPIProtocol, @unchecked Sendable {
    private let database: AppDatabase

    init(database: AppDatabase) {
        self.database = database
    }

    // MARK: - Pieces

    func fetchAllPieces() async throws -> [MusicPiece] {
        try await database.dbWriter.read { db in
            try MusicPiece.fetchAll(db)
        }
    }

    func createPiece(_ piece: MusicPiece) async throws {
        try await database.dbWriter.write { db in
            try piece.insert(db)
        }
    }

    func updatePiece(_ piece: MusicPiece) async throws {
        try await database.dbWriter.write { db in
            try piece.update(db)
        }
    }

    func deletePiece(id: UUID) async throws {
        try await database.dbWriter.write { db in
            _ = try MusicPiece.deleteOne(db, key: id.uuidString)
        }
    }

    // MARK: - Practice Logs

    func fetchAllLogs() async throws -> [PracticeLogEntry] {
        try await database.dbWriter.read { db in
            try PracticeLogEntry
                .order(Column("date").desc)
                .fetchAll(db)
        }
    }

    func fetchLogs(forPieceId pieceId: UUID) async throws -> [PracticeLogEntry] {
        try await database.dbWriter.read { db in
            try PracticeLogEntry
                .filter(Column("pieceId") == pieceId.uuidString)
                .order(Column("date").desc)
                .fetchAll(db)
        }
    }

    func createLog(_ entry: PracticeLogEntry) async throws {
        try await database.dbWriter.write { db in
            try entry.insert(db)
        }
    }

    // MARK: - Piece Progress

    func fetchProgress(forPieceId pieceId: UUID) async throws -> PieceProgress? {
        try await database.dbWriter.read { db in
            try PieceProgress.fetchOne(db, key: pieceId.uuidString)
        }
    }

    func upsertProgress(_ progress: PieceProgress) async throws {
        try await database.dbWriter.write { db in
            try progress.save(db)
        }
    }

    // MARK: - Bar Progress

    func fetchBarProgress(forPieceId pieceId: UUID) async throws -> [Int: BarProgress] {
        try await database.dbWriter.read { db in
            let records = try BarProgressRecord
                .filter(Column("pieceId") == pieceId.uuidString)
                .fetchAll(db)
            var result: [Int: BarProgress] = [:]
            for record in records {
                result[record.barNumber] = record.toModel()
            }
            return result
        }
    }

    func upsertBarProgress(forPieceId pieceId: UUID, bars: [Int: BarProgress]) async throws {
        try await database.dbWriter.write { db in
            // Delete existing bar progress for this piece
            try BarProgressRecord
                .filter(Column("pieceId") == pieceId.uuidString)
                .deleteAll(db)

            // Insert all bars
            for (_, barProgress) in bars {
                let record = BarProgressRecord(pieceId: pieceId, barProgress: barProgress)
                try record.insert(db)
            }
        }
    }

    // MARK: - Sessions

    func fetchSession(forPieceId pieceId: UUID) async throws -> PracticeSession? {
        try await database.dbWriter.read { db in
            guard let sessionRecord = try PracticeSessionRecord
                .filter(Column("pieceId") == pieceId.uuidString)
                .fetchOne(db) else {
                return nil
            }

            guard let piece = try MusicPiece.fetchOne(db, key: pieceId.uuidString) else {
                return nil
            }

            let segmentRecords = try PracticeSegmentRecord
                .filter(Column("sessionId") == sessionRecord.id)
                .order(Column("sortOrder").asc)
                .fetchAll(db)

            let segments = segmentRecords.map { $0.toModel() }

            return PracticeSession(
                id: UUID(uuidString: sessionRecord.id) ?? UUID(),
                piece: piece,
                barsRange: sessionRecord.barsRange,
                tempo: sessionRecord.tempo,
                reason: sessionRecord.reason,
                estimatedDuration: sessionRecord.estimatedDuration,
                segmentCount: sessionRecord.segmentCount,
                barSelection: sessionRecord.barSelection,
                segments: segments
            )
        }
    }

    func upsertSession(_ session: PracticeSession) async throws {
        try await database.dbWriter.write { db in
            // Delete existing session for this piece (cascade deletes segments)
            try PracticeSessionRecord
                .filter(Column("pieceId") == session.piece.id.uuidString)
                .deleteAll(db)

            // Insert session record
            let sessionRecord = PracticeSessionRecord(session: session)
            try sessionRecord.insert(db)

            // Insert segment records
            for (index, segment) in session.segments.enumerated() {
                let segmentRecord = PracticeSegmentRecord(
                    segment: segment,
                    sessionId: session.id,
                    sortOrder: index
                )
                try segmentRecord.insert(db)
            }
        }
    }

    func deleteSession(forPieceId pieceId: UUID) async throws {
        try await database.dbWriter.write { db in
            try PracticeSessionRecord
                .filter(Column("pieceId") == pieceId.uuidString)
                .deleteAll(db)
        }
    }

    // MARK: - Saved Selections

    func fetchSavedSelections(forPieceId pieceId: UUID) async throws -> [SavedSelection] {
        try await database.dbWriter.read { db in
            try SavedSelectionRecord
                .filter(Column("pieceId") == pieceId.uuidString)
                .fetchAll(db)
                .map { $0.toModel() }
        }
    }

    func createSavedSelection(_ selection: SavedSelection) async throws {
        try await database.dbWriter.write { db in
            let record = SavedSelectionRecord(selection: selection)
            try record.insert(db)
        }
    }

    func updateSavedSelection(_ selection: SavedSelection) async throws {
        try await database.dbWriter.write { db in
            let record = SavedSelectionRecord(selection: selection)
            try record.update(db)
        }
    }

    func deleteSavedSelection(id: UUID) async throws {
        try await database.dbWriter.write { db in
            _ = try SavedSelectionRecord.deleteOne(db, key: id.uuidString)
        }
    }

    // MARK: - Seeding

    func seedIfNeeded() async throws {
        try await database.dbWriter.write { db in
            let count = try MusicPiece.fetchCount(db)
            guard count == 0 else { return }

            // Insert seed pieces
            for piece in SeedData.pieces {
                try piece.insert(db)
            }

            // Insert seed practice logs
            for entry in SeedData.practiceLogEntries {
                try entry.insert(db)
            }

            // Insert seed progress
            try SeedData.chopinProgress.insert(db)

            // Insert seed saved selections
            for selection in SeedData.savedSelections {
                let record = SavedSelectionRecord(selection: selection)
                try record.insert(db)
            }
        }
    }
}
