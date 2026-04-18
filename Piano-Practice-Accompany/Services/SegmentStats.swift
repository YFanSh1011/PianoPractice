import Foundation

/// Derives per-segment stats used by the dashboard inline panel. Pure
/// functions over AppState — no side effects.
enum SegmentStats {

    struct Summary {
        let attemptCount: Int
        let cleanRateAtCurrentTempo: Double?  // 0..1; nil if no attempts at that tempo
        let lastAttempt: Attempt?
        let rationale: String
    }

    static func summary(for segment: Segment, piece: Piece?, allAttempts: [Attempt]) -> Summary {
        let forSegment = allAttempts.filter { $0.segmentId == segment.id }
                                     .sorted { $0.startedAt > $1.startedAt }
        let atCurrent = forSegment.filter { $0.tempo == segment.currentTempo }
        let cleanRate: Double? = atCurrent.isEmpty
            ? nil
            : atCurrent.map(\.cleanRate).reduce(0, +) / Double(atCurrent.count)

        return Summary(
            attemptCount: forSegment.count,
            cleanRateAtCurrentTempo: cleanRate,
            lastAttempt: forSegment.first,
            rationale: rationale(segment: segment, piece: piece, recentAtCurrent: atCurrent)
        )
    }

    private static func rationale(segment: Segment,
                                  piece: Piece?,
                                  recentAtCurrent: [Attempt]) -> String {
        let final = RecommendationEngine.pieceFinalTempo(for: segment, piece: piece)

        if segment.status == .maintenance {
            return "At target — in maintenance"
        }
        if segment.status == .archived {
            return "Archived — out of rotation"
        }

        let recent = Array(recentAtCurrent.prefix(5))
        if recent.isEmpty {
            return "New at \(segment.currentTempo) BPM — no attempts yet"
        }

        let avg = recent.map(\.cleanRate).reduce(0, +) / Double(recent.count)
        let pct = Int(round(avg * 100))
        let tempo = segment.currentTempo
        let n = recent.count

        if avg >= 0.8 {
            if tempo >= final {
                return "Ready to lock at target: \(pct)% clean over last \(n)"
            }
            return "Ready to advance: \(pct)% clean at \(tempo) BPM over last \(n)"
        } else if avg >= 0.6 {
            return "Holding at \(tempo) BPM: \(pct)% clean over last \(n)"
        } else {
            return "Struggling at \(tempo) BPM: \(pct)% clean — consider a lower tempo"
        }
    }
}
