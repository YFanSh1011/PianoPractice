import Foundation
import GRDB

extension PieceProgress: FetchableRecord, PersistableRecord {
    static let databaseTableName = "piece_progress"

    enum Columns: String, ColumnExpression {
        case pieceId, totalBars, newBars, learningBars, stableBars, masteredBars
    }

    init(row: Row) {
        self.init(
            pieceId: UUID(uuidString: row[Columns.pieceId]) ?? UUID(),
            totalBars: row[Columns.totalBars],
            newBars: row[Columns.newBars],
            learningBars: row[Columns.learningBars],
            stableBars: row[Columns.stableBars],
            masteredBars: row[Columns.masteredBars]
        )
    }

    func encode(to container: inout PersistenceContainer) {
        container[Columns.pieceId] = pieceId.uuidString
        container[Columns.totalBars] = totalBars
        container[Columns.newBars] = newBars
        container[Columns.learningBars] = learningBars
        container[Columns.stableBars] = stableBars
        container[Columns.masteredBars] = masteredBars
    }
}
