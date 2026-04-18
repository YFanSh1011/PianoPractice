import PDFKit
import UIKit

/// Custom PDFPage subclass that draws segment highlight rectangles as
/// part of the page's native render cycle. This replaces PDFAnnotation,
/// which has known issues on iPadOS where annotations added
/// programmatically don't reliably redraw in singlePageContinuous mode.
///
/// PDFKit calls `draw(with:to:)` on every zoom / scroll / redraw, so our
/// overlays always appear with the page content — no refresh nudges,
/// no coordinate math on scroll ticks.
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
        for overlay in overlays {
            let fillAlpha: CGFloat = overlay.isSelected ? 0.4 : 0.22
            let strokeAlpha: CGFloat = overlay.isSelected ? 1.0 : 0.9
            let width: CGFloat = overlay.isSelected ? 3 : 2
            context.setFillColor(overlay.color.withAlphaComponent(fillAlpha).cgColor)
            context.setStrokeColor(overlay.color.withAlphaComponent(strokeAlpha).cgColor)
            context.setLineWidth(width)
            context.fill(overlay.rect)
            context.stroke(overlay.rect)
        }
        context.restoreGState()
    }
}

/// Document delegate that tells PDFKit to instantiate our custom page
/// class for every page in the document. Must be set on the PDFDocument
/// BEFORE the document is handed to a PDFView (or pages are accessed).
final class SegmentHighlightDocumentDelegate: NSObject, PDFDocumentDelegate {
    func classForPage() -> AnyClass {
        SegmentHighlightPage.self
    }
}
