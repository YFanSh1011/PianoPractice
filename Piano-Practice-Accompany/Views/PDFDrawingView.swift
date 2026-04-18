import UIKit
import PDFKit

/// Overlay that sits above the PDFView and captures 1-finger pans for
/// drawing new segment rectangles. Renders the in-progress preview as a
/// plain `UIView` child (no CAShapeLayer) — subview with an explicit
/// frame is the most reliable way to draw a rectangle on screen.
///
/// Multi-touch events pass through to the PDFView below via a
/// `point(inside:with:)` override so the user can two-finger-pan the PDF.
final class PDFDrawingView: UIView {

    weak var pdfView: PDFView?
    /// Page-coordinate-space rectangle handed back to the caller when the
    /// user releases a non-trivial drag. Called on the main thread.
    var onRectangleFinished: ((Int, CGRect) -> Void)?

    private let previewBox = UIView()
    private var panRecognizer: UIPanGestureRecognizer!
    private var startPoint: CGPoint?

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
        isUserInteractionEnabled = true

        previewBox.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.22)
        previewBox.layer.borderColor = UIColor.systemBlue.cgColor
        previewBox.layer.borderWidth = 2
        previewBox.layer.cornerRadius = 2
        previewBox.isUserInteractionEnabled = false
        previewBox.isHidden = true
        addSubview(previewBox)

        panRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panRecognizer.minimumNumberOfTouches = 1
        panRecognizer.maximumNumberOfTouches = 1
        addGestureRecognizer(panRecognizer)
    }

    /// Multi-touch events (e.g., 2-finger pan) should reach the PDFView
    /// below this overlay, not this view — so we decline to be the hit
    /// target when more than one touch is in flight.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if let event, (event.allTouches?.count ?? 1) > 1 {
            return false
        }
        return super.point(inside: point, with: event)
    }

    // MARK: - Gesture

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        let current = recognizer.location(in: self)
        switch recognizer.state {
        case .began:
            startPoint = current
            previewBox.frame = CGRect(origin: current, size: .zero)
            previewBox.isHidden = false
        case .changed:
            if let start = startPoint {
                previewBox.frame = Self.rect(from: start, to: current)
            }
        case .ended:
            defer {
                startPoint = nil
                previewBox.isHidden = true
            }
            if let start = startPoint {
                finishRect(from: start, to: current)
            }
        case .cancelled, .failed:
            startPoint = nil
            previewBox.isHidden = true
        default:
            break
        }
    }

    private static func rect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
    }

    private func finishRect(from start: CGPoint, to end: CGPoint) {
        let viewRect = Self.rect(from: start, to: end)
        guard viewRect.width > 20, viewRect.height > 12 else { return }
        guard let pdfView, let doc = pdfView.document else { return }
        guard let page = pdfView.page(for: start, nearest: true) else { return }

        let tl = pdfView.convert(CGPoint(x: viewRect.minX, y: viewRect.minY), to: page)
        let br = pdfView.convert(CGPoint(x: viewRect.maxX, y: viewRect.maxY), to: page)
        let pdfRect = CGRect(
            x: min(tl.x, br.x),
            y: min(tl.y, br.y),
            width: abs(br.x - tl.x),
            height: abs(br.y - tl.y)
        )
        let pageBounds = page.bounds(for: .mediaBox)
        let clipped = pdfRect.intersection(pageBounds)
        guard clipped.width > 4, clipped.height > 4 else { return }
        let pageIndex = doc.index(for: page)
        onRectangleFinished?(pageIndex, clipped)
    }
}
