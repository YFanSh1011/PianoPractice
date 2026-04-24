import Foundation

enum RecommendationEngine {

    /// Section 6.1 — piece target or 120 as placeholder.
    static func pieceFinalTempo(for segment: Segment, piece: Piece?) -> Int {
        if let final = segment.finalTargetTempo { return final }
        if let pieceTarget = piece?.targetTempo { return pieceTarget }
        return 120
    }

    /// Rep-mode "bump" target: next tempo the segment should practice at after
    /// a fully-clean set. Capped at the piece's final target so we never
    /// overshoot. Shared between the prompt's displayed value and the
    /// persistence path in `DrillScreen.save(with:)` so they cannot diverge.
    static func bumpedTempo(for segment: Segment, currentTempo: Int, piece: Piece?) -> Int {
        min(pieceFinalTempo(for: segment, piece: piece), currentTempo + 5)
    }

    /// Rule 2. Returns updated segment after adjusting currentTempo.
    static func applyTempoProgression(segment inSegment: Segment, attempt: Attempt, piece: Piece?) -> Segment {
        var segment = inSegment
        let cleanRate = attempt.cleanRate
        let finalTarget = pieceFinalTempo(for: segment, piece: piece)
        let floor = max(40, Int(Double(finalTarget) * 0.3))

        if cleanRate >= 0.8 {
            segment.currentTempo = min(finalTarget, segment.currentTempo + 5)
        } else if cleanRate >= 0.6 {
            // hold
        } else {
            segment.currentTempo = max(floor, segment.currentTempo - 5)
        }
        return segment
    }

    /// Rule 3 — transition to maintenance when at target and last 3 distinct
    /// sessions including this segment all had cleanRate >= 0.8 at >= target tempo.
    static func maybeTransitionToMaintenance(segment inSegment: Segment, allAttempts: [Attempt], piece: Piece?) -> Segment {
        var segment = inSegment
        let finalTarget = pieceFinalTempo(for: segment, piece: piece)
        guard segment.currentTempo >= finalTarget, segment.status == .active else {
            return segment
        }
        let attemptsForSeg = allAttempts.filter { $0.segmentId == segment.id }
        // Group by session (distinct session IDs), take last 3 unique.
        var seen = Set<UUID>()
        var recentSessions: [UUID] = []
        for att in attemptsForSeg.sorted(by: { $0.startedAt > $1.startedAt }) {
            if !seen.contains(att.sessionId) {
                seen.insert(att.sessionId)
                recentSessions.append(att.sessionId)
                if recentSessions.count == 3 { break }
            }
        }
        guard recentSessions.count == 3 else { return segment }
        for sessionId in recentSessions {
            let atts = attemptsForSeg.filter { $0.sessionId == sessionId }
            // Session qualifies if any attempt in it had cleanRate >= 0.8 at >= target
            let qualifies = atts.contains { $0.cleanRate >= 0.8 && $0.tempo >= finalTarget }
            if !qualifies { return segment }
        }
        segment.status = .maintenance
        return segment
    }

    /// Rule 4 — drop back to active if a maintenance session goes rough.
    static func maybeDemoteMaintenance(segment inSegment: Segment, attempt: Attempt) -> Segment {
        var segment = inSegment
        if segment.status == .maintenance && attempt.cleanRate < 0.6 {
            segment.status = .active
        }
        return segment
    }

    /// Rule 5 — priority score.
    static func priority(for segment: Segment, piece: Piece?, now: Date = Date()) -> Double {
        guard segment.status != .archived else { return 0 }
        let finalTarget = pieceFinalTempo(for: segment, piece: piece)
        let daysSince: Double = {
            if let last = segment.lastPracticedAt {
                let d = now.timeIntervalSince(last) / 86_400
                return max(1, min(d, 14))
            }
            return 14 // never practiced — big priority boost
        }()
        let distance = Double(max(1, finalTarget - segment.currentTempo)) / 10.0
        let statusMultiplier: Double = {
            switch segment.status {
            case .active: return 1.0
            case .maintenance: return 0.3
            case .archived: return 0.0
            }
        }()
        return daysSince * distance * statusMultiplier
    }

    /// Rule 6 + 7 — recommended session composition.
    static func recommend(for pieceId: UUID, pieces: [Piece], segments: [Segment]) -> SessionRecommendation {
        let piece = pieces.first(where: { $0.id == pieceId })
        let pieceSegments = segments.filter { $0.pieceId == pieceId }

        // Exclude archived and merge children from the recommendation pool
        let mergedChildren = Set(pieceSegments.compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }.flatMap { $0 })
        let selectable = pieceSegments.filter { $0.status != .archived && !mergedChildren.contains($0.id) }

        let sorted = GeometricSort.sort(selectable, all: segments)

        let warmUp = sorted.first

        let active = selectable.filter { $0.status == .active && $0.id != warmUp?.id }
        let maintenance = selectable.filter { $0.status == .maintenance && $0.id != warmUp?.id }

        let byPriority = active.sorted {
            priority(for: $0, piece: piece) > priority(for: $1, piece: piece)
        }
        let pushCount = min(5, byPriority.count)
        let pushIds = Array(byPriority.prefix(pushCount)).map { $0.id }

        let maintByPriority = maintenance.sorted {
            priority(for: $0, piece: piece) > priority(for: $1, piece: piece)
        }
        let maintIds = Array(maintByPriority.prefix(2)).map { $0.id }

        // Whole-piece run suggestion (Rule 7).
        let activeOnly = selectable.filter { $0.status == .active }
        let atReadyCount = activeOnly.filter {
            let final = pieceFinalTempo(for: $0, piece: piece)
            return Double($0.currentTempo) >= Double(final) * 0.9
        }.count
        let wholePiece: Bool
        if activeOnly.isEmpty {
            wholePiece = false
        } else {
            wholePiece = Double(atReadyCount) / Double(activeOnly.count) >= 0.8
        }

        return SessionRecommendation(
            warmUpSegmentId: warmUp?.id,
            pushSegmentIds: pushIds,
            maintenanceSegmentIds: maintIds,
            suggestWholePieceRun: wholePiece
        )
    }

    /// Warm-up tempo: 85% of warm-up segment's current tempo, floored at 40.
    static func warmUpTempo(for segment: Segment) -> Int {
        max(40, Int(round(Double(segment.currentTempo) * 0.85)))
    }

    /// "More drills" logic per §6.2 of the session-model addendum. Segments
    /// already drilled in the current session have their priority halved to
    /// avoid infinite loops on the same passage. No warm-up on repeat runs —
    /// the user is already warm.
    static func recommendMore(for pieceId: UUID,
                              alreadyDrilledThisSession: Set<UUID>,
                              pieces: [Piece],
                              segments: [Segment],
                              attempts: [Attempt]) -> SessionRecommendation {
        let piece = pieces.first(where: { $0.id == pieceId })
        let pieceSegments = segments.filter { $0.pieceId == pieceId }
        let mergedChildren = Set(pieceSegments
            .compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }
            .flatMap { $0 })
        let selectable = pieceSegments.filter {
            $0.status != .archived && !mergedChildren.contains($0.id)
        }

        func adjustedPriority(_ seg: Segment) -> Double {
            let base = priority(for: seg, piece: piece)
            let repeatPenalty: Double = alreadyDrilledThisSession.contains(seg.id) ? 0.5 : 1.0
            return base * repeatPenalty
        }

        let active = selectable.filter { $0.status == .active }
        let maintenance = selectable.filter { $0.status == .maintenance }

        let activeByPriority = active.sorted { adjustedPriority($0) > adjustedPriority($1) }
        let pushIds = Array(activeByPriority.prefix(5)).map { $0.id }

        let maintByPriority = maintenance.sorted { adjustedPriority($0) > adjustedPriority($1) }
        let maintIds = Array(maintByPriority.prefix(2)).map { $0.id }

        return SessionRecommendation(
            warmUpSegmentId: nil,
            pushSegmentIds: pushIds,
            maintenanceSegmentIds: maintIds,
            suggestWholePieceRun: false
        )
    }
}
