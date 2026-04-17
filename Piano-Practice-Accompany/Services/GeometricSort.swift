import Foundation
import CoreGraphics

/// Reading-order comparator for PDF bounds. Assumes PDFKit coordinate space
/// (bottom-left origin, Y increases upward). Page comes first; within a page,
/// bounds in the same "system" sort left-to-right; otherwise top-to-bottom.
enum GeometricSort {

    static func readingOrder(_ a: SegmentBounds, _ b: SegmentBounds) -> Bool {
        if a.pageIndex != b.pageIndex {
            return a.pageIndex < b.pageIndex
        }
        if inSameSystem(a.rect, b.rect) {
            return a.rect.minX < b.rect.minX
        }
        // PDF coords: higher Y means closer to top of page. We want top-first.
        return a.rect.midY > b.rect.midY
    }

    static func inSameSystem(_ a: CGRect, _ b: CGRect) -> Bool {
        let overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        let smallerHeight = min(a.height, b.height)
        return smallerHeight > 0 && overlap > smallerHeight * 0.5
    }

    static func firstBounds(of segment: Segment, allSegments: [Segment]) -> SegmentBounds {
        switch segment.kind {
        case .atomic:
            guard let first = segment.bounds.sorted(by: readingOrder).first else {
                return SegmentBounds(pageIndex: 0, rect: .zero)
            }
            return first
        case .merged:
            if let childIds = segment.childSegmentIds {
                let children = childIds.compactMap { id in allSegments.first(where: { $0.id == id }) }
                let sortedChildren = sort(children, all: allSegments)
                if let first = sortedChildren.first {
                    return firstBounds(of: first, allSegments: allSegments)
                }
            }
            return segment.bounds.sorted(by: readingOrder).first
                ?? SegmentBounds(pageIndex: 0, rect: .zero)
        }
    }

    static func sort(_ segments: [Segment], all: [Segment]) -> [Segment] {
        segments.sorted { a, b in
            readingOrder(firstBounds(of: a, allSegments: all),
                         firstBounds(of: b, allSegments: all))
        }
    }

    /// Sort segments belonging to a single piece. Children of a merged segment
    /// are grouped immediately after their parent (stable sub-order).
    static func sortedForDisplay(pieceSegments all: [Segment]) -> [Segment] {
        let children = Set(all.compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }.flatMap { $0 })
        let topLevel = all.filter { !children.contains($0.id) }
        let sortedTop = sort(topLevel, all: all)

        var result: [Segment] = []
        for seg in sortedTop {
            result.append(seg)
            if seg.kind == .merged, let ids = seg.childSegmentIds {
                let childSegments = ids.compactMap { id in all.first(where: { $0.id == id }) }
                let sortedChildren = sort(childSegments, all: all)
                result.append(contentsOf: sortedChildren)
            }
        }
        return result
    }
}
