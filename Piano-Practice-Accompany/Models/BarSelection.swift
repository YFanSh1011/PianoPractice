import Foundation
import CoreGraphics

/// Represents a selected region on a PDF page using PDF page coordinates
/// These coordinates are in PDF points and are zoom-independent
struct BarSelection: Codable, Equatable, Sendable {
    /// One highlight box per staff system row
    var regions: [SelectionRegion]

    /// Optional bar number metadata from auto-detection
    var startBar: Int?
    var endBar: Int?

    /// A single highlight region on a PDF page
    struct SelectionRegion: Codable, Equatable, Sendable {
        var pageIndex: Int
        var x: CGFloat
        var y: CGFloat
        var width: CGFloat
        var height: CGFloat

        var rect: CGRect {
            CGRect(x: x, y: y, width: width, height: height)
        }
    }

    // MARK: - Backward-compat computed properties (first region)

    var pageIndex: Int { regions.first?.pageIndex ?? 0 }
    var x: CGFloat { regions.first?.x ?? 0 }
    var y: CGFloat { regions.first?.y ?? 0 }
    var width: CGFloat { regions.first?.width ?? 0 }
    var height: CGFloat { regions.first?.height ?? 0 }
    var rect: CGRect { regions.first?.rect ?? .zero }

    // MARK: - Inits

    /// Single-region convenience init (existing API)
    init(pageIndex: Int = 0, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, startBar: Int? = nil, endBar: Int? = nil) {
        self.regions = [SelectionRegion(pageIndex: pageIndex, x: x, y: y, width: width, height: height)]
        self.startBar = startBar
        self.endBar = endBar
    }

    /// Single-region convenience init from CGRect
    init(pageIndex: Int = 0, rect: CGRect, startBar: Int? = nil, endBar: Int? = nil) {
        self.regions = [SelectionRegion(pageIndex: pageIndex, x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height)]
        self.startBar = startBar
        self.endBar = endBar
    }

    /// Multi-region init
    init(regions: [SelectionRegion], startBar: Int? = nil, endBar: Int? = nil) {
        self.regions = regions
        self.startBar = startBar
        self.endBar = endBar
    }

    /// Example selections for mock data (in PDF points for a typical music sheet)
    /// Assuming a standard Letter size PDF (612 x 792 points)
    static let chopinBars12_14 = BarSelection(
        pageIndex: 0,
        x: 150,
        y: 500,
        width: 120,
        height: 100,
        startBar: 12,
        endBar: 14
    )

    static let bachBars1_8 = BarSelection(
        pageIndex: 0,
        x: 100,
        y: 450,
        width: 200,
        height: 80,
        startBar: 1,
        endBar: 8
    )
}
