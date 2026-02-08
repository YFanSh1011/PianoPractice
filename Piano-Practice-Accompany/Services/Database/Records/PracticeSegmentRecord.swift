import Foundation
import GRDB
import CoreGraphics

struct PracticeSegmentRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "practice_segment"

    var id: String
    var sessionId: String
    var sortOrder: Int
    var barsRange: String
    var tempo: Int
    var tag: String
    var selPageIndex: Int?
    var selX: Double?
    var selY: Double?
    var selWidth: Double?
    var selHeight: Double?

    init(segment: PracticeSegment, sessionId: UUID, sortOrder: Int) {
        self.id = segment.id.uuidString
        self.sessionId = sessionId.uuidString
        self.sortOrder = sortOrder
        self.barsRange = segment.barsRange
        self.tempo = segment.tempo
        self.tag = segment.tag
        if let sel = segment.barSelection {
            self.selPageIndex = sel.pageIndex
            self.selX = Double(sel.x)
            self.selY = Double(sel.y)
            self.selWidth = Double(sel.width)
            self.selHeight = Double(sel.height)
        }
    }

    func toModel() -> PracticeSegment {
        var barSel: BarSelection? = nil
        if let pageIndex = selPageIndex,
           let x = selX, let y = selY,
           let w = selWidth, let h = selHeight {
            barSel = BarSelection(
                pageIndex: pageIndex,
                x: CGFloat(x),
                y: CGFloat(y),
                width: CGFloat(w),
                height: CGFloat(h)
            )
        }
        return PracticeSegment(
            id: UUID(uuidString: id) ?? UUID(),
            barsRange: barsRange,
            tempo: tempo,
            tag: tag,
            barSelection: barSel
        )
    }
}
