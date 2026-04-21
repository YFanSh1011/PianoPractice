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

    /// Bottom number of the time signature (e.g., 4 for 4/4, 8 for 6/8).
    /// Cosmetic only — the metronome behaviour depends on `beatsPerMeasure`
    /// and `beatGrouping`, not on the denominator. Optional; nil → 4.
    var beatUnit: Int?

    /// Breakdown of the measure into accent groups. E.g. `[2, 2]` for 4/4
    /// means two strong beats on 1 and 3. `[3, 2]` for 5/4 means strong on
    /// 1 and 4. Must sum to `beatsPerMeasure`. Nil → use the default for
    /// the current `beatsPerMeasure`.
    var beatGrouping: [Int]?

    /// Total number of bars in the piece — optional piece-level stat the
    /// user can enter manually to track progress ("I've segmented 40 of 120
    /// bars"). Nil if unknown.
    var totalBars: Int?
}

extension Piece {
    /// Resolves `beatsPerMeasure` with the 4/4 default.
    var resolvedBeatsPerMeasure: Int {
        beatsPerMeasure ?? 4
    }

    /// Resolves `beatUnit` with a sensible default per numerator — 6/8,
    /// 9/8, 12/8 and 11/8 default to eighths, everything else to quarters.
    var resolvedBeatUnit: Int {
        if let u = beatUnit { return u }
        switch resolvedBeatsPerMeasure {
        case 6, 9, 11, 12: return 8
        default: return 4
        }
    }

    /// Resolves `beatGrouping`, falling back to the canonical default for
    /// the resolved beats-per-measure. Always returns a grouping that sums
    /// to `resolvedBeatsPerMeasure`.
    var resolvedBeatGrouping: [Int] {
        let beats = resolvedBeatsPerMeasure
        if let g = beatGrouping, !g.isEmpty, g.reduce(0, +) == beats {
            return g
        }
        return Piece.defaultBeatGrouping(forBeatsPerMeasure: beats)
    }

    /// Canonical default grouping for a given numerator. Even meters split
    /// as pairs (4 → [2,2]); 3/6/9/12 → all-threes; 5 → [3,2]; 7 → [4,3];
    /// 11 → [3,3,3,2]. Anything else → a single group (no sub-accent).
    static func defaultBeatGrouping(forBeatsPerMeasure beats: Int) -> [Int] {
        switch beats {
        case 2: return [2]
        case 3: return [3]
        case 4: return [2, 2]
        case 5: return [3, 2]
        case 6: return [3, 3]
        case 7: return [4, 3]
        case 8: return [4, 4]
        case 9: return [3, 3, 3]
        case 11: return [3, 3, 3, 2]
        case 12: return [3, 3, 3, 3]
        default:
            if beats <= 0 { return [1] }
            return [beats]
        }
    }
}
