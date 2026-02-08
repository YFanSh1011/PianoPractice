import Foundation
import GRDB
import CoreGraphics

struct SavedSelectionRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "saved_selection"

    var id: String
    var pieceId: String
    var name: String
    var lastUsed: Double
    var createdDate: Double
    var selPageIndex: Int
    var selX: Double
    var selY: Double
    var selWidth: Double
    var selHeight: Double

    init(selection: SavedSelection) {
        self.id = selection.id.uuidString
        self.pieceId = selection.pieceId.uuidString
        self.name = selection.name
        self.lastUsed = selection.lastUsed.timeIntervalSinceReferenceDate
        self.createdDate = selection.createdDate.timeIntervalSinceReferenceDate
        self.selPageIndex = selection.barSelection.pageIndex
        self.selX = Double(selection.barSelection.x)
        self.selY = Double(selection.barSelection.y)
        self.selWidth = Double(selection.barSelection.width)
        self.selHeight = Double(selection.barSelection.height)
    }

    func toModel() -> SavedSelection {
        SavedSelection(
            id: UUID(uuidString: id) ?? UUID(),
            pieceId: UUID(uuidString: pieceId) ?? UUID(),
            name: name,
            barSelection: BarSelection(
                pageIndex: selPageIndex,
                x: CGFloat(selX),
                y: CGFloat(selY),
                width: CGFloat(selWidth),
                height: CGFloat(selHeight)
            ),
            lastUsed: Date(timeIntervalSinceReferenceDate: lastUsed),
            createdDate: Date(timeIntervalSinceReferenceDate: createdDate)
        )
    }
}
