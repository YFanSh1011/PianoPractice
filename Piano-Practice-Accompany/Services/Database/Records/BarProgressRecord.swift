import Foundation
import GRDB

struct BarProgressRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "bar_progress"

    var pieceId: String
    var barNumber: Int
    var state: String
    var practiceCount: Int
    var lastPracticed: Double?
    var successfulReps: Int
    var totalReps: Int
    var nextReviewDate: Double?
    var intervalDays: Double
    var currentTempo: Int?
    var maxCleanTempo: Int?
    var consecutiveReviewSuccesses: Int
    var reviewDifficultyAdjustment: Int

    init(pieceId: UUID, barProgress: BarProgress) {
        self.pieceId = pieceId.uuidString
        self.barNumber = barProgress.barNumber
        self.state = barProgress.state.rawValue
        self.practiceCount = barProgress.practiceCount
        self.lastPracticed = barProgress.lastPracticed?.timeIntervalSinceReferenceDate
        self.successfulReps = barProgress.successfulReps
        self.totalReps = barProgress.totalReps
        self.nextReviewDate = barProgress.nextReviewDate?.timeIntervalSinceReferenceDate
        self.intervalDays = barProgress.intervalDays
        self.currentTempo = barProgress.currentTempo
        self.maxCleanTempo = barProgress.maxCleanTempo
        self.consecutiveReviewSuccesses = barProgress.consecutiveReviewSuccesses
        self.reviewDifficultyAdjustment = barProgress.reviewDifficultyAdjustment
    }

    func toModel() -> BarProgress {
        BarProgress(
            barNumber: barNumber,
            state: ProgressState(rawValue: state) ?? .new,
            practiceCount: practiceCount,
            lastPracticed: lastPracticed.map { Date(timeIntervalSinceReferenceDate: $0) },
            successfulReps: successfulReps,
            totalReps: totalReps,
            nextReviewDate: nextReviewDate.map { Date(timeIntervalSinceReferenceDate: $0) },
            intervalDays: intervalDays,
            currentTempo: currentTempo,
            maxCleanTempo: maxCleanTempo,
            consecutiveReviewSuccesses: consecutiveReviewSuccesses,
            reviewDifficultyAdjustment: reviewDifficultyAdjustment
        )
    }
}
