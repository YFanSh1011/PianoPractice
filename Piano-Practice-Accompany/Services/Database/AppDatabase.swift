import Foundation
import GRDB

struct AppDatabase: Sendable {
    let dbWriter: DatabasePool

    init(_ dbWriter: DatabasePool) throws {
        self.dbWriter = dbWriter
        try migrator.migrate(dbWriter)
    }

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        #if DEBUG
        migrator.eraseDatabaseOnSchemaChange = true
        #endif

        migrator.registerMigration("v1") { db in
            // music_piece
            try db.create(table: "music_piece") { t in
                t.primaryKey("id", .text).notNull()
                t.column("composer", .text).notNull()
                t.column("title", .text).notNull()
                t.column("key", .text).notNull()
                t.column("lastPracticed", .double).notNull()
                t.column("isFocus", .boolean).notNull().defaults(to: false)
                t.column("totalBars", .integer)
                t.column("targetBPM", .integer)
                t.column("pdfFileName", .text)
            }

            // practice_log_entry
            try db.create(table: "practice_log_entry") { t in
                t.primaryKey("id", .text).notNull()
                t.column("pieceId", .text).notNull()
                    .references("music_piece", onDelete: .cascade)
                t.column("date", .double).notNull()
                t.column("barsRange", .text).notNull()
                t.column("tempo", .integer).notNull()
                t.column("outcome", .text).notNull()
            }

            // piece_progress
            try db.create(table: "piece_progress") { t in
                t.primaryKey("pieceId", .text).notNull()
                    .references("music_piece", onDelete: .cascade)
                t.column("totalBars", .integer).notNull()
                t.column("newBars", .integer).notNull().defaults(to: 0)
                t.column("learningBars", .integer).notNull().defaults(to: 0)
                t.column("stableBars", .integer).notNull().defaults(to: 0)
                t.column("masteredBars", .integer).notNull().defaults(to: 0)
            }

            // bar_progress
            try db.create(table: "bar_progress") { t in
                t.column("pieceId", .text).notNull()
                    .references("music_piece", onDelete: .cascade)
                t.column("barNumber", .integer).notNull()
                t.column("state", .text).notNull().defaults(to: "New")
                t.column("practiceCount", .integer).notNull().defaults(to: 0)
                t.column("lastPracticed", .double)
                t.column("successfulReps", .integer).notNull().defaults(to: 0)
                t.column("totalReps", .integer).notNull().defaults(to: 0)
                t.primaryKey(["pieceId", "barNumber"])
            }

            // saved_selection
            try db.create(table: "saved_selection") { t in
                t.primaryKey("id", .text).notNull()
                t.column("pieceId", .text).notNull()
                    .references("music_piece", onDelete: .cascade)
                t.column("name", .text).notNull()
                t.column("lastUsed", .double).notNull()
                t.column("createdDate", .double).notNull()
                // Flattened BarSelection
                t.column("selPageIndex", .integer).notNull()
                t.column("selX", .double).notNull()
                t.column("selY", .double).notNull()
                t.column("selWidth", .double).notNull()
                t.column("selHeight", .double).notNull()
            }

            // practice_session
            try db.create(table: "practice_session") { t in
                t.primaryKey("id", .text).notNull()
                t.column("pieceId", .text).notNull()
                    .references("music_piece", onDelete: .cascade)
                    .unique()
                t.column("barsRange", .text).notNull()
                t.column("tempo", .integer).notNull()
                t.column("reason", .text).notNull()
                t.column("estimatedDuration", .text).notNull()
                t.column("segmentCount", .integer).notNull()
                // Flattened optional BarSelection
                t.column("selPageIndex", .integer)
                t.column("selX", .double)
                t.column("selY", .double)
                t.column("selWidth", .double)
                t.column("selHeight", .double)
            }

            // practice_segment
            try db.create(table: "practice_segment") { t in
                t.primaryKey("id", .text).notNull()
                t.column("sessionId", .text).notNull()
                    .references("practice_session", onDelete: .cascade)
                t.column("sortOrder", .integer).notNull()
                t.column("barsRange", .text).notNull()
                t.column("tempo", .integer).notNull()
                t.column("tag", .text).notNull()
                // Flattened optional BarSelection
                t.column("selPageIndex", .integer)
                t.column("selX", .double)
                t.column("selY", .double)
                t.column("selWidth", .double)
                t.column("selHeight", .double)
            }
        }

        migrator.registerMigration("v2") { db in
            // Add spaced repetition fields to bar_progress
            try db.alter(table: "bar_progress") { t in
                t.add(column: "nextReviewDate", .double)
                t.add(column: "intervalDays", .double).notNull().defaults(to: 0)
            }
        }

        migrator.registerMigration("v3") { db in
            // Add tempo tracking and adaptive criterion fields to bar_progress
            try db.alter(table: "bar_progress") { t in
                t.add(column: "currentTempo", .integer)
                t.add(column: "maxCleanTempo", .integer)
                t.add(column: "consecutiveReviewSuccesses", .integer).notNull().defaults(to: 0)
                t.add(column: "reviewDifficultyAdjustment", .integer).notNull().defaults(to: 0)
            }
        }

        migrator.registerMigration("v4") { db in
            // Add multi-region JSON and bar number columns
            try db.alter(table: "saved_selection") { t in
                t.add(column: "selRegionsJSON", .text)
                t.add(column: "selStartBar", .integer)
                t.add(column: "selEndBar", .integer)
            }
            try db.alter(table: "practice_session") { t in
                t.add(column: "selRegionsJSON", .text)
                t.add(column: "selStartBar", .integer)
                t.add(column: "selEndBar", .integer)
            }
            try db.alter(table: "practice_segment") { t in
                t.add(column: "selRegionsJSON", .text)
                t.add(column: "selStartBar", .integer)
                t.add(column: "selEndBar", .integer)
            }
        }

        return migrator
    }

    static func makeShared() -> AppDatabase {
        do {
            let fileManager = FileManager.default
            let appSupportURL = try fileManager.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let dbDirectoryURL = appSupportURL.appendingPathComponent("Database", isDirectory: true)
            try fileManager.createDirectory(at: dbDirectoryURL, withIntermediateDirectories: true)

            let dbURL = dbDirectoryURL.appendingPathComponent("piano-practice.sqlite")
            let dbPool = try DatabasePool(path: dbURL.path)
            return try AppDatabase(dbPool)
        } catch {
            fatalError("Failed to initialize database: \(error)")
        }
    }
}
