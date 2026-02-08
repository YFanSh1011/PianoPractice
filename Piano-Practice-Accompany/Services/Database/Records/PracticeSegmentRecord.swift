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
    var selRegionsJSON: String?
    var selStartBar: Int?
    var selEndBar: Int?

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
            self.selStartBar = sel.startBar
            self.selEndBar = sel.endBar
            if let data = try? JSONEncoder().encode(sel.regions) {
                self.selRegionsJSON = String(data: data, encoding: .utf8)
            }
        }
    }

    func toModel() -> PracticeSegment {
        var barSel: BarSelection? = nil
        if let json = selRegionsJSON,
           let data = json.data(using: .utf8),
           let regions = try? JSONDecoder().decode([BarSelection.SelectionRegion].self, from: data),
           !regions.isEmpty {
            barSel = BarSelection(regions: regions, startBar: selStartBar, endBar: selEndBar)
        } else if let pageIndex = selPageIndex,
                  let x = selX, let y = selY,
                  let w = selWidth, let h = selHeight {
            barSel = BarSelection(
                pageIndex: pageIndex,
                x: CGFloat(x),
                y: CGFloat(y),
                width: CGFloat(w),
                height: CGFloat(h),
                startBar: selStartBar,
                endBar: selEndBar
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
