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
    var selRegionsJSON: String?
    var selStartBar: Int?
    var selEndBar: Int?

    init(selection: SavedSelection) {
        self.id = selection.id.uuidString
        self.pieceId = selection.pieceId.uuidString
        self.name = selection.name
        self.lastUsed = selection.lastUsed.timeIntervalSinceReferenceDate
        self.createdDate = selection.createdDate.timeIntervalSinceReferenceDate
        // First region for backward compat flat columns
        self.selPageIndex = selection.barSelection.pageIndex
        self.selX = Double(selection.barSelection.x)
        self.selY = Double(selection.barSelection.y)
        self.selWidth = Double(selection.barSelection.width)
        self.selHeight = Double(selection.barSelection.height)
        self.selStartBar = selection.barSelection.startBar
        self.selEndBar = selection.barSelection.endBar
        // Encode all regions as JSON
        if let data = try? JSONEncoder().encode(selection.barSelection.regions) {
            self.selRegionsJSON = String(data: data, encoding: .utf8)
        }
    }

    func toModel() -> SavedSelection {
        let barSelection: BarSelection
        if let json = selRegionsJSON,
           let data = json.data(using: .utf8),
           let regions = try? JSONDecoder().decode([BarSelection.SelectionRegion].self, from: data),
           !regions.isEmpty {
            barSelection = BarSelection(regions: regions, startBar: selStartBar, endBar: selEndBar)
        } else {
            // Fall back to old flat columns (single region)
            barSelection = BarSelection(
                pageIndex: selPageIndex,
                x: CGFloat(selX),
                y: CGFloat(selY),
                width: CGFloat(selWidth),
                height: CGFloat(selHeight),
                startBar: selStartBar,
                endBar: selEndBar
            )
        }
        return SavedSelection(
            id: UUID(uuidString: id) ?? UUID(),
            pieceId: UUID(uuidString: pieceId) ?? UUID(),
            name: name,
            barSelection: barSelection,
            lastUsed: Date(timeIntervalSinceReferenceDate: lastUsed),
            createdDate: Date(timeIntervalSinceReferenceDate: createdDate)
        )
    }
}
