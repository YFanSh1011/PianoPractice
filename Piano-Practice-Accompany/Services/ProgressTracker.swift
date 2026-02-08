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
    var currentTempo: Int?
    var maxCleanTempo: Int?
    var consecutiveReviewSuccesses: Int
    var reviewDifficultyAdjustment: Int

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

    init(barNumber: Int, state: ProgressState, practiceCount: Int, lastPracticed: Date?, successfulReps: Int, totalReps: Int, nextReviewDate: Date?, intervalDays: Double, currentTempo: Int? = nil, maxCleanTempo: Int? = nil, consecutiveReviewSuccesses: Int = 0, reviewDifficultyAdjustment: Int = 0) {
        self.barNumber = barNumber
        self.state = state
        self.practiceCount = practiceCount
        self.lastPracticed = lastPracticed
        self.successfulReps = successfulReps
        self.totalReps = totalReps
        self.nextReviewDate = nextReviewDate
        self.intervalDays = intervalDays
        self.currentTempo = currentTempo
        self.maxCleanTempo = maxCleanTempo
        self.consecutiveReviewSuccesses = consecutiveReviewSuccesses
        self.reviewDifficultyAdjustment = reviewDifficultyAdjustment
    }
}

/// Manages progress tracking and state transitions for individual bars
class ProgressTracker {

    /// Adaptive stability criterion based on bar state
    static func stabilityCriterion(for bar: BarProgress) -> Int {
        let base: Int
        switch bar.state {
        case .new:       base = 5
        case .learning:  base = 4
        case .stable:    base = 3
        case .mastered:  base = 2
        }
        return min(base + bar.reviewDifficultyAdjustment, 5)
    }

    /// Suggested practice tempo based on historical data
    static func suggestedTempo(for bar: BarProgress, targetBPM: Int) -> Int {
        guard let maxClean = bar.maxCleanTempo else {
            return max(40, targetBPM / 2)
        }

        if bar.consecutiveReviewSuccesses >= 2 {
            let bump = max(5, Int(Double(maxClean) * 0.1))
            let suggested = min(maxClean + bump, targetBPM)
            return (suggested / 5) * 5
        }

        return maxClean
    }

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
    static func updateBarProgress(bar: BarProgress, outcome: String, tempo: Int? = nil, maxConsecutiveClean: Int? = nil, criterion: Int? = nil) -> BarProgress {
        var updatedBar = bar

        // Save practice tempo
        if let tempo = tempo {
            updatedBar.currentTempo = tempo
        }

        // Determine effective outcome using partial credit
        let effectiveOutcome: String
        if let maxClean = maxConsecutiveClean, let crit = criterion, crit > 0 {
            let completionRatio = Double(maxClean) / Double(crit)
            if completionRatio >= 1.0 {
                effectiveOutcome = "Clean"
            } else if completionRatio >= 0.5 {
                effectiveOutcome = "Partial"
            } else {
                effectiveOutcome = outcome
            }
        } else {
            effectiveOutcome = outcome
        }

        updatedBar.practiceCount += 1
        updatedBar.totalReps += 1
        updatedBar.lastPracticed = Date()

        // Count successful repetitions (Clean or Partial outcomes)
        if effectiveOutcome == "Clean" || effectiveOutcome == "Partial" {
            updatedBar.successfulReps += 1
        }

        // Update tempo tracking
        if effectiveOutcome == "Clean", let tempo = tempo {
            if tempo > (updatedBar.maxCleanTempo ?? 0) {
                updatedBar.maxCleanTempo = tempo
            }
            updatedBar.consecutiveReviewSuccesses += 1
        } else if effectiveOutcome != "Clean" && effectiveOutcome != "Partial" {
            updatedBar.consecutiveReviewSuccesses = 0
        }

        // Failed review increases difficulty adjustment
        let previousState = bar.state
        if (previousState == .stable || previousState == .mastered) && effectiveOutcome != "Clean" && effectiveOutcome != "Partial" {
            updatedBar.reviewDifficultyAdjustment = min(updatedBar.reviewDifficultyAdjustment + 1, 3)
        } else if effectiveOutcome == "Clean" {
            updatedBar.reviewDifficultyAdjustment = max(updatedBar.reviewDifficultyAdjustment - 1, 0)
        }

        // Recalculate state based on new data
        updatedBar.state = calculateBarState(bar: updatedBar)

        // Compute next review date using SM2-inspired algorithm
        updatedBar = computeNextReview(bar: updatedBar, outcome: effectiveOutcome, previousState: previousState)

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
            } else if outcome == "Partial" {
                // Partial: modest interval expansion (×1.3)
                let newInterval = max(1.0, bar.intervalDays * 1.3)
                updatedBar.intervalDays = min(newInterval, 5.0)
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
            } else if outcome == "Partial" {
                // Partial: modest expansion, stay in current range
                let newInterval = max(5.0, bar.intervalDays * 1.3)
                updatedBar.intervalDays = min(newInterval, 10.0)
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
            } else if outcome == "Partial" {
                // Partial: keep interval moderate
                let newInterval = max(14.0, bar.intervalDays * 1.3)
                updatedBar.intervalDays = min(newInterval, 28.0)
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
