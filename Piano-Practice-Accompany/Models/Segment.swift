import Foundation
import CoreGraphics

enum SegmentKind: String, Codable {
    case atomic
    case merged
}

enum SegmentStatus: String, Codable {
    case active
    case maintenance
    case archived
}

enum DrillMode: String, Codable, CaseIterable, Identifiable {
    case rep
    case time
    var id: String { rawValue }
    var label: String {
        switch self {
        case .rep: return "Rep"
        case .time: return "Time"
        }
    }
}

struct SegmentBounds: Codable, Hashable {
    var pageIndex: Int
    var rect: CGRect
}

struct Segment: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var pieceId: UUID
    var kind: SegmentKind = .atomic
    var bounds: [SegmentBounds]
    var childSegmentIds: [UUID]?

    var name: String
    var targetTempo: Int
    var finalTargetTempo: Int?
    var currentTempo: Int

    var defaultDrillMode: DrillMode = .rep
    var repModeTargetReps: Int = 5
    var timeModeDurationSeconds: Int = 60

    var status: SegmentStatus = .active
    var createdAt: Date
    var lastPracticedAt: Date?
}
