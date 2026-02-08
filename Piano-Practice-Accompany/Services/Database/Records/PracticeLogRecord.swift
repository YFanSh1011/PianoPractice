import Foundation
import GRDB

extension PracticeLogEntry: FetchableRecord, PersistableRecord {
    static let databaseTableName = "practice_log_entry"

    enum Columns: String, ColumnExpression {
        case id, pieceId, date, barsRange, tempo, outcome
    }

    init(row: Row) {
        self.init(
            id: UUID(uuidString: row[Columns.id]) ?? UUID(),
            pieceId: UUID(uuidString: row[Columns.pieceId]) ?? UUID(),
            date: Date(timeIntervalSinceReferenceDate: row[Columns.date]),
            barsRange: row[Columns.barsRange],
            tempo: row[Columns.tempo],
            outcome: row[Columns.outcome]
        )
    }

    func encode(to container: inout PersistenceContainer) {
        container[Columns.id] = id.uuidString
        container[Columns.pieceId] = pieceId.uuidString
        container[Columns.date] = date.timeIntervalSinceReferenceDate
        container[Columns.barsRange] = barsRange
        container[Columns.tempo] = tempo
        container[Columns.outcome] = outcome
    }
}
