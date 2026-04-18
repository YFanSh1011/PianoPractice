import Foundation

/// Captures the most-recent rectangle-draw action so segmentation-mode UI
/// can (a) show a toast naming the segment and (b) undo just that action.
enum LastDrawnAction: Equatable {
    /// User drew a rectangle that became a brand-new segment.
    case created(segmentId: UUID)
    /// User drew a rectangle that appended to an existing segment.
    /// `regionIndex` is the index into `segment.bounds` that was added.
    case extended(segmentId: UUID, regionIndex: Int)

    var segmentId: UUID {
        switch self {
        case .created(let id): return id
        case .extended(let id, _): return id
        }
    }
}
