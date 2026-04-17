import UIKit
import PDFKit

/// Draws translucent rectangles over the PDFView for each segment bounds.
final class PDFSegmentOverlayView: UIView {

    private var boxes: [Box] = []

    private struct Box {
        let rect: CGRect
        let color: UIColor
        let selected: Bool
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        for box in boxes {
            let fillColor = box.color.withAlphaComponent(box.selected ? 0.35 : 0.22)
            let strokeColor = box.color.withAlphaComponent(box.selected ? 1.0 : 0.7)
            ctx.setFillColor(fillColor.cgColor)
            ctx.setStrokeColor(strokeColor.cgColor)
            ctx.setLineWidth(box.selected ? 2.5 : 1.5)
            ctx.fill(box.rect)
            ctx.stroke(box.rect)
        }
    }

    func update(pdfView: PDFView, segments: [Segment], selectedSegmentId: UUID?) {
        guard let document = pdfView.document else {
            boxes = []
            setNeedsDisplay()
            return
        }
        var newBoxes: [Box] = []
        for segment in segments {
            let color: UIColor
            switch segment.status {
            case .active: color = .systemBlue
            case .maintenance: color = .systemGreen
            case .archived: color = .systemGray
            }
            let selected = segment.id == selectedSegmentId
            for bound in segment.bounds {
                guard bound.pageIndex >= 0,
                      bound.pageIndex < document.pageCount,
                      let page = document.page(at: bound.pageIndex) else { continue }
                let converted = convertRect(bound.rect, page: page, pdfView: pdfView)
                if converted.intersects(bounds) {
                    newBoxes.append(Box(rect: converted, color: color, selected: selected))
                }
            }
        }
        self.boxes = newBoxes
        setNeedsDisplay()
    }

    private func convertRect(_ rect: CGRect, page: PDFPage, pdfView: PDFView) -> CGRect {
        let tl = pdfView.convert(CGPoint(x: rect.minX, y: rect.maxY), from: page)
        let br = pdfView.convert(CGPoint(x: rect.maxX, y: rect.minY), from: page)
        let origin = CGPoint(x: min(tl.x, br.x), y: min(tl.y, br.y))
        let size = CGSize(width: abs(br.x - tl.x), height: abs(br.y - tl.y))
        return CGRect(origin: origin, size: size)
    }
}
