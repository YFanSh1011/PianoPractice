import Foundation

/// Tracks individual bar progress states
struct BarProgress: Codable {
    let barNumber: Int
    var state: ProgressState
    var practiceCount: Int
    var lastPracticed: Date?
    var successfulReps: Int
    var totalReps: Int
    var nextReviewDate: Date?
    var intervalDays: Double

    var successRate: Double {
        guard totalReps > 0 else { return 0 }
        return Double(successfulReps) / Double(totalReps)
    }

    /// Whether this bar is due for review (nextReviewDate <= today)
    var isDueForReview: Bool {
        guard let reviewDate = nextReviewDate else { return false }
        return reviewDate <= Date()
    }

    /// How many days overdue this bar is (negative means not yet due)
    var daysOverdue: Int {
        guard let reviewDate = nextReviewDate else { return 0 }
        return Calendar.current.dateComponents([.day], from: reviewDate, to: Date()).day ?? 0
    }
}

/// Manages progress tracking and state transitions for individual bars
class ProgressTracker {

    /// Calculate progress state based on practice history
    static func calculateBarState(bar: BarProgress) -> ProgressState {
        // Never practiced → New
        if bar.practiceCount == 0 {
            return .new
        }

        // Practiced 1-3 times with varying success → Learning
        if bar.practiceCount <= 3 {
            return .learning
        }

        // Practiced 4-7 times with good success rate (>70%) → Stable
        if bar.practiceCount <= 7 && bar.successRate >= 0.7 {
            return .stable
        }

        // Practiced 8+ times with excellent success rate (>85%) → Mastered
        if bar.practiceCount >= 8 && bar.successRate >= 0.85 {
            return .mastered
        }

        // Check for regression: if success rate drops below 60%, back to Learning
        if bar.successRate < 0.6 {
            return .learning
        }

        // Default to current state or Stable
        return bar.state == .new ? .learning : bar.state
    }

    /// Update bar progress after a practice repetition
    static func updateBarProgress(bar: BarProgress, outcome: String) -> BarProgress {
        var updatedBar = bar
        updatedBar.practiceCount += 1
        updatedBar.totalReps += 1
        updatedBar.lastPracticed = Date()

        // Count successful repetitions (Clean outcomes)
        if outcome == "Clean" {
            updatedBar.successfulReps += 1
        }

        // Recalculate state based on new data
        let previousState = bar.state
        updatedBar.state = calculateBarState(bar: updatedBar)

        // Compute next review date using SM2-inspired algorithm
        updatedBar = computeNextReview(bar: updatedBar, outcome: outcome, previousState: previousState)

        return updatedBar
    }

    /// SM2-inspired spaced repetition interval computation
    static func computeNextReview(bar: BarProgress, outcome: String, previousState: ProgressState) -> BarProgress {
        var updatedBar = bar
        let now = Date()

        switch updatedBar.state {
        case .new:
            // Shouldn't happen after practice, but just in case
            updatedBar.nextReviewDate = nil
            updatedBar.intervalDays = 0

        case .learning:
            if outcome == "Clean" {
                // Success: expand interval (double previous, min 1 day)
                let newInterval = max(1.0, bar.intervalDays * 2.0)
                // Cap learning intervals at 7 days
                updatedBar.intervalDays = min(newInterval, 7.0)
            } else {
                // Fail or Mixed: reset interval to 1 day
                updatedBar.intervalDays = 1.0
            }
            updatedBar.nextReviewDate = Calendar.current.date(byAdding: .day, value: Int(updatedBar.intervalDays), to: now)

        case .stable:
            if outcome == "Clean" {
                // Stable bars: review in 7–14 days
                let newInterval = max(7.0, bar.intervalDays * 1.5)
                updatedBar.intervalDays = min(newInterval, 14.0)
            } else {
                // Regression risk: tighten review to 3 days
                updatedBar.intervalDays = 3.0
            }
            updatedBar.nextReviewDate = Calendar.current.date(byAdding: .day, value: Int(updatedBar.intervalDays), to: now)

        case .mastered:
            if outcome == "Clean" {
                // Mastered bars: review in 21–42 days
                let newInterval = max(21.0, bar.intervalDays * 1.5)
                updatedBar.intervalDays = min(newInterval, 42.0)
            } else {
                // Regression risk: tighten review to 7 days
                updatedBar.intervalDays = 7.0
            }
            updatedBar.nextReviewDate = Calendar.current.date(byAdding: .day, value: Int(updatedBar.intervalDays), to: now)
        }

        return updatedBar
    }

    /// Initialize bar progress for a new piece
    static func initializeProgress(totalBars: Int) -> [Int: BarProgress] {
        var barProgress: [Int: BarProgress] = [:]

        for barNum in 1...totalBars {
            barProgress[barNum] = BarProgress(
                barNumber: barNum,
                state: .new,
                practiceCount: 0,
                lastPracticed: nil,
                successfulReps: 0,
                totalReps: 0,
                nextReviewDate: nil,
                intervalDays: 0
            )
        }

        return barProgress
    }

    /// Calculate piece progress summary from individual bar states
    static func calculatePieceProgress(pieceId: UUID, barProgress: [Int: BarProgress], totalBars: Int) -> PieceProgress {
        var newCount = 0
        var learningCount = 0
        var stableCount = 0
        var masteredCount = 0

        for barNum in 1...totalBars {
            if let bar = barProgress[barNum] {
                switch bar.state {
                case .new:
                    newCount += 1
                case .learning:
                    learningCount += 1
                case .stable:
                    stableCount += 1
                case .mastered:
                    masteredCount += 1
                }
            } else {
                // Bar not found - treat as new
                newCount += 1
            }
        }

        return PieceProgress(
            pieceId: pieceId,
            totalBars: totalBars,
            newBars: newCount,
            learningBars: learningCount,
            stableBars: stableCount,
            masteredBars: masteredCount
        )
    }

    /// Parse bar range string (e.g., "Bars 12-14") into array of bar numbers
    static func parseBarsRange(_ barsRange: String) -> [Int] {
        // Extract numbers from format "Bars 12-14" or "Bars 12–14"
        let components = barsRange.replacingOccurrences(of: "Bars ", with: "")
            .replacingOccurrences(of: "–", with: "-")
            .split(separator: "-")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }

        guard components.count == 2,
              let start = components.first,
              let end = components.last else {
            return []
        }

        return Array(start...end)
    }
}
