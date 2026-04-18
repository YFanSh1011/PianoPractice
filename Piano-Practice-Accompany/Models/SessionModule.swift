import Foundation

enum ModuleKind: String, Codable, CaseIterable, Identifiable {
    case guidedPractice
    case freePractice
    case segmentation
    case runThrough

    var id: String { rawValue }

    var label: String {
        switch self {
        case .guidedPractice: return "Guided practice"
        case .freePractice: return "Free practice"
        case .segmentation: return "Segmentation"
        case .runThrough: return "Run-through"
        }
    }

    var shortLabel: String {
        switch self {
        case .guidedPractice: return "Guided"
        case .freePractice: return "Free"
        case .segmentation: return "Segmenting"
        case .runThrough: return "Run-through"
        }
    }

    var systemImage: String {
        switch self {
        case .guidedPractice: return "target"
        case .freePractice: return "music.note"
        case .segmentation: return "rectangle.dashed.badge.plus"
        case .runThrough: return "forward.end.alt"
        }
    }
}

struct SessionModule: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var sessionId: UUID
    var kind: ModuleKind
    var startedAt: Date
    var endedAt: Date?
    var contextSegmentIds: [UUID] = []
    var attemptIds: [UUID] = []
    var runThroughResult: AttemptResult?

    var durationSeconds: Int? {
        guard let endedAt else { return nil }
        return Int(endedAt.timeIntervalSince(startedAt))
    }
}
