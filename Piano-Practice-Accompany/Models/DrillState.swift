import Foundation

struct DrillState {
    var segmentId: UUID
    var mode: DrillMode
    var tempo: Int
    var startedAt: Date = Date()
    var pendingRepResults: [AttemptResult] = []
    var pendingTimeModeResult: AttemptResult? = nil
    var remainingSeconds: Int? = nil
    var timerStarted: Bool = false

    var consecutiveCleanCount: Int {
        var maxCount = 0
        var running = 0
        for r in pendingRepResults {
            if r == .clean {
                running += 1
                maxCount = max(maxCount, running)
            } else {
                running = 0
            }
        }
        return maxCount
    }

    var currentConsecutiveClean: Int {
        var running = 0
        for r in pendingRepResults.reversed() {
            if r == .clean { running += 1 } else { break }
        }
        return running
    }
}

struct SessionRecommendation {
    var warmUpSegmentId: UUID?
    var pushSegmentIds: [UUID]
    var maintenanceSegmentIds: [UUID]
    var suggestWholePieceRun: Bool
    var orderedSegmentIds: [UUID] {
        var result: [UUID] = []
        if let warmUpSegmentId { result.append(warmUpSegmentId) }
        result.append(contentsOf: pushSegmentIds)
        result.append(contentsOf: maintenanceSegmentIds)
        return result
    }
}
