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
        }
    }

    var barSelection: BarSelection? {
        guard let pageIndex = selPageIndex,
              let x = selX, let y = selY,
              let w = selWidth, let h = selHeight else { return nil }
        return BarSelection(
            pageIndex: pageIndex,
            x: CGFloat(x),
            y: CGFloat(y),
            width: CGFloat(w),
            height: CGFloat(h)
        )
    }
}
