import UIKit
import PDFKit

/// Transparent view sitting on top of the PDFView during segmentation mode.
/// Captures pan gestures and converts the resulting rectangle into
/// PDF-page coordinates before invoking `onRectangleFinished`.
final class PDFDrawingView: UIView {

    weak var pdfView: PDFView?
    var onRectangleFinished: ((Int, CGRect) -> Void)?

    private var startPoint: CGPoint?
    private var currentPoint: CGPoint?
    private var panRecognizer: UIPanGestureRecognizer!

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = .clear
        isOpaque = false
        panRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panRecognizer.maximumNumberOfTouches = 1
        panRecognizer.minimumNumberOfTouches = 1
        addGestureRecognizer(panRecognizer)
    }

    func update() {
        setNeedsDisplay()
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        let point = recognizer.location(in: self)
        switch recognizer.state {
        case .began:
            startPoint = point
            currentPoint = point
            setNeedsDisplay()
        case .changed:
            currentPoint = point
            setNeedsDisplay()
        case .ended:
            defer {
                startPoint = nil
                currentPoint = nil
                setNeedsDisplay()
            }
            guard let start = startPoint, let end = currentPoint else { return }
            finishRect(from: start, to: end)
        case .cancelled, .failed:
            startPoint = nil
            currentPoint = nil
            setNeedsDisplay()
        default:
            break
        }
    }

    private func finishRect(from start: CGPoint, to end: CGPoint) {
        let viewRect = CGRect(x: min(start.x, end.x),
                              y: min(start.y, end.y),
                              width: abs(end.x - start.x),
                              height: abs(end.y - start.y))
        guard viewRect.width > 20, viewRect.height > 12 else { return }
        guard let pdfView, let doc = pdfView.document else { return }
        guard let page = pdfView.page(for: start, nearest: true) else { return }

        let tl = pdfView.convert(CGPoint(x: viewRect.minX, y: viewRect.minY), to: page)
        let br = pdfView.convert(CGPoint(x: viewRect.maxX, y: viewRect.maxY), to: page)
        let minX = min(tl.x, br.x)
        let maxX = max(tl.x, br.x)
        let minY = min(tl.y, br.y)
        let maxY = max(tl.y, br.y)
        let pdfRect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        let pageIndex = doc.index(for: page)

        let pageBounds = page.bounds(for: .mediaBox)
        let clipped = pdfRect.intersection(pageBounds)
        if clipped.width > 4 && clipped.height > 4 {
            onRectangleFinished?(pageIndex, clipped)
        }
    }

    override func draw(_ rect: CGRect) {
        guard let start = startPoint, let current = currentPoint,
              let ctx = UIGraphicsGetCurrentContext() else { return }
        let drawRect = CGRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
        ctx.setFillColor(UIColor.systemBlue.withAlphaComponent(0.2).cgColor)
        ctx.setStrokeColor(UIColor.systemBlue.cgColor)
        ctx.setLineWidth(2)
        ctx.setLineDash(phase: 0, lengths: [6, 4])
        ctx.fill(drawRect)
        ctx.stroke(drawRect)
    }
}
