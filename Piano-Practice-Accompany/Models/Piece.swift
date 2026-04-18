import Foundation
import CoreGraphics

struct BarNumberMapEntry: Codable, Hashable {
    var pageIndex: Int
    var barNumber: Int
    var position: CGPoint
}

struct Piece: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var composer: String?
    var pdfFilename: String
    var targetTempo: Int?
    var createdAt: Date
    var lastPracticedAt: Date?

    var detectedTempo: Int?
    var detectedTempoAccepted: Bool = false
    var detectedTempoDismissed: Bool = false
    var barNumberMap: [BarNumberMapEntry] = []

    /// Top number of the time signature — how many beats per measure (e.g., 4
    /// for 4/4, 3 for 3/4). Optional; nil falls back to 4.
    var beatsPerMeasure: Int?

    /// Total number of bars in the piece — optional piece-level stat the
    /// user can enter manually to track progress ("I've segmented 40 of 120
    /// bars"). Nil if unknown.
    var totalBars: Int?
}
