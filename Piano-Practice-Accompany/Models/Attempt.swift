import Foundation

enum AttemptResult: String, Codable {
    case clean
    case rough
    case solid
    case mixed
    case roughOverall
}

struct Attempt: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var segmentId: UUID
    var sessionId: UUID
    var moduleId: UUID?
    var startedAt: Date
    var mode: DrillMode
    var tempo: Int

    var repResults: [AttemptResult]?
    var consecutiveCleanCount: Int?

    var durationSeconds: Int?
    var overallResult: AttemptResult?

    var notes: String?

    var cleanRate: Double {
        switch mode {
        case .rep:
            guard let reps = repResults, !reps.isEmpty else { return 0 }
            let cleanCount = reps.filter { $0 == .clean }.count
            return Double(cleanCount) / Double(reps.count)
        case .time:
            switch overallResult {
            case .solid: return 0.9
            case .mixed: return 0.7
            case .roughOverall: return 0.3
            default: return 0
            }
        }
    }
}
