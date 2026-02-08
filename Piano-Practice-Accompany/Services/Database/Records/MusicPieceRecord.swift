import Foundation
import GRDB

extension MusicPiece: FetchableRecord, PersistableRecord {
    static let databaseTableName = "music_piece"

    enum Columns: String, ColumnExpression {
        case id, composer, title, key, lastPracticed, isFocus, totalBars, targetBPM, pdfFileName
    }

    init(row: Row) {
        self.init(
            id: UUID(uuidString: row[Columns.id]) ?? UUID(),
            composer: row[Columns.composer],
            title: row[Columns.title],
            key: row[Columns.key],
            lastPracticed: Date(timeIntervalSinceReferenceDate: row[Columns.lastPracticed]),
            isFocus: row[Columns.isFocus],
            totalBars: row[Columns.totalBars] as Int?,
            targetBPM: row[Columns.targetBPM] as Int?,
            pdfFileName: row[Columns.pdfFileName] as String?
        )
    }

    func encode(to container: inout PersistenceContainer) {
        container[Columns.id] = id.uuidString
        container[Columns.composer] = composer
        container[Columns.title] = title
        container[Columns.key] = key
        container[Columns.lastPracticed] = lastPracticed.timeIntervalSinceReferenceDate
        container[Columns.isFocus] = isFocus
        container[Columns.totalBars] = totalBars
        container[Columns.targetBPM] = targetBPM
        container[Columns.pdfFileName] = pdfFileName
    }
}
