import Foundation
import GRDB
import CoreGraphics

struct PracticeSessionRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "practice_session"

    var id: String
    var pieceId: String
    var barsRange: String
    var tempo: Int
    var reason: String
    var estimatedDuration: String
    var segmentCount: Int
    var selPageIndex: Int?
    var selX: Double?
    var selY: Double?
    var selWidth: Double?
    var selHeight: Double?
    var selRegionsJSON: String?
    var selStartBar: Int?
    var selEndBar: Int?

    init(session: PracticeSession) {
        self.id = session.id.uuidString
        self.pieceId = session.piece.id.uuidString
        self.barsRange = session.barsRange
        self.tempo = session.tempo
        self.reason = session.reason
        self.estimatedDuration = session.estimatedDuration
        self.segmentCount = session.segmentCount
        if let sel = session.barSelection {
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

    var barSelection: BarSelection? {
        if let json = selRegionsJSON,
           let data = json.data(using: .utf8),
           let regions = try? JSONDecoder().decode([BarSelection.SelectionRegion].self, from: data),
           !regions.isEmpty {
            return BarSelection(regions: regions, startBar: selStartBar, endBar: selEndBar)
        }
        guard let pageIndex = selPageIndex,
              let x = selX, let y = selY,
              let w = selWidth, let h = selHeight else { return nil }
        return BarSelection(
            pageIndex: pageIndex,
            x: CGFloat(x),
            y: CGFloat(y),
            width: CGFloat(w),
            height: CGFloat(h),
            startBar: selStartBar,
            endBar: selEndBar
        )
    }
}
