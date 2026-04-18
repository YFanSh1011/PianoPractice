import PDFKit
import UIKit

/// Custom PDFPage subclass that draws segment highlight rectangles as
/// part of the page's native render cycle. This replaces PDFAnnotation,
/// which has known issues on iPadOS where annotations added
/// programmatically don't reliably redraw in singlePageContinuous mode.
///
/// Rect coordinates are in the page's native coordinate space (mediaBox,
/// bottom-left origin). `segmentId` is stashed so tap-hit-testing in
/// PDFReaderContainerView can map a hit back to a segment.
final class SegmentHighlightPage: PDFPage {

    struct Overlay {
        let segmentId: UUID
        let rect: CGRect
        let color: UIColor
        let isSelected: Bool
    }

    var overlays: [Overlay] = []

    override func draw(with box: PDFDisplayBox, to context: CGContext) {
        super.draw(with: box, to: context)
        guard !overlays.isEmpty else { return }

        context.saveGState()
        // §2.17 — module-hue fill at 14%, 1.5pt stroke (2pt selected), 6pt
        // corner radius, multiply blend so the score remains legible.
        context.setBlendMode(.multiply)

        for overlay in overlays {
            let fillAlpha: CGFloat = 0.14
            let width: CGFloat = overlay.isSelected ? 2 : 1.5

            context.setFillColor(overlay.color.withAlphaComponent(fillAlpha).cgColor)
            context.setStrokeColor(overlay.color.cgColor)
            context.setLineWidth(width)

            let path = UIBezierPath(roundedRect: overlay.rect, cornerRadius: 6)
            context.addPath(path.cgPath)
            context.drawPath(using: .fillStroke)
        }

        // Selected — outer ink-colored ring, 2pt offset outside the rect.
        // Drawn without multiply so it reads as a foreground selection chrome.
        context.setBlendMode(.normal)
        for overlay in overlays where overlay.isSelected {
            let inkColor = UIColor(ppHex: 0x101217)
            context.setStrokeColor(inkColor.cgColor)
            context.setLineWidth(2)
            let outerRect = overlay.rect.insetBy(dx: -2, dy: -2)
            let outerPath = UIBezierPath(roundedRect: outerRect, cornerRadius: 8)
            context.addPath(outerPath.cgPath)
            context.strokePath()
        }
        context.restoreGState()
    }
}

extension UIColor {
    /// Hex initialiser for the CG path. Matches the SwiftUI token.
    convenience init(ppHex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((ppHex >> 16) & 0xFF) / 255,
            green: CGFloat((ppHex >> 8) & 0xFF) / 255,
            blue: CGFloat(ppHex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

/// Document delegate that tells PDFKit to instantiate our custom page
/// class for every page in the document. Must be set on the PDFDocument
/// BEFORE the document is handed to a PDFView.
final class SegmentHighlightDocumentDelegate: NSObject, PDFDocumentDelegate {
    func classForPage() -> AnyClass {
        SegmentHighlightPage.self
    }
}
