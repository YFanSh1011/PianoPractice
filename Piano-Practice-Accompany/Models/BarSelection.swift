import Foundation
import CoreGraphics

/// Represents a selected region on a PDF page using PDF page coordinates
/// These coordinates are in PDF points and are zoom-independent
struct BarSelection: Codable, Equatable {
    /// Page index (0-based)
    var pageIndex: Int

    /// Rectangle in PDF page coordinate system (in points)
    /// Origin is bottom-left in PDF coordinate system
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    init(pageIndex: Int = 0, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        self.pageIndex = pageIndex
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    init(pageIndex: Int = 0, rect: CGRect) {
        self.pageIndex = pageIndex
        self.x = rect.origin.x
        self.y = rect.origin.y
        self.width = rect.width
        self.height = rect.height
    }

    /// Example selections for mock data (in PDF points for a typical music sheet)
    /// Assuming a standard Letter size PDF (612 x 792 points)
    static let chopinBars12_14 = BarSelection(
        pageIndex: 0,
        x: 150,
        y: 500,
        width: 120,
        height: 100
    )

    static let bachBars1_8 = BarSelection(
        pageIndex: 0,
        x: 100,
        y: 450,
        width: 200,
        height: 80
    )
}
