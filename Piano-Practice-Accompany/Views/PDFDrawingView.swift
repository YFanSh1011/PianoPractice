import UIKit
import PDFKit

/// Overlay that sits above the PDFView and captures 1-finger pans for
/// drawing new segment rectangles. Renders the in-progress preview as a
/// plain `UIView` child — subview with an explicit frame is the most
/// reliable way to draw a rectangle on screen.
///
/// Multi-touch events pass through to the PDFView below via a
/// `point(inside:with:)` override so the user can two-finger-pan the PDF.
final class PDFDrawingView: UIView {

    weak var pdfView: PDFView?
    var onRectangleFinished: ((Int, CGRect) -> Void)?

    private let previewBox = UIView()
    private var panRecognizer: UIPanGestureRecognizer!
    private var startPoint: CGPoint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
        print("🎨DRAW PDFDrawingView.init frame=\(frame)")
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

    override func layoutSubviews() {
        super.layoutSubviews()
        print("🎨DRAW PDFDrawingView.layoutSubviews bounds=\(bounds) hidden=\(isHidden) userInteract=\(isUserInteractionEnabled)")
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let touchCount = event?.allTouches?.count ?? 0
        if touchCount > 1 {
            print("🎨DRAW point(inside) touchCount=\(touchCount) → passthrough")
            return false
        }
        let inside = super.point(inside: point, with: event)
        if touchCount > 0 {
            print("🎨DRAW point(inside) touchCount=\(touchCount) point=\(point) inside=\(inside)")
        }
        return inside
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let touchCount = event?.allTouches?.count ?? 0
        let result = super.hitTest(point, with: event)
        if touchCount > 0 {
            print("🎨DRAW hitTest touchCount=\(touchCount) point=\(point) result=\(type(of: result as Any))")
        }
        return result
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        let current = recognizer.location(in: self)
        let numTouches = recognizer.numberOfTouches
        print("🎨DRAW handlePan state=\(stateName(recognizer.state)) touches=\(numTouches) loc=\(current)")
        switch recognizer.state {
        case .began:
            startPoint = current
            previewBox.frame = CGRect(origin: current, size: .zero)
            previewBox.isHidden = false
            print("🎨DRAW  .began start=\(current) previewBox.frame=\(previewBox.frame) hidden=\(previewBox.isHidden)")
        case .changed:
            if let start = startPoint {
                previewBox.frame = Self.rect(from: start, to: current)
                print("🎨DRAW  .changed frame=\(previewBox.frame) superviewFrame=\(superview?.frame ?? .zero) visible=\(!previewBox.isHidden)")
            }
        case .ended:
            defer {
                startPoint = nil
                previewBox.isHidden = true
            }
            if let start = startPoint {
                print("🎨DRAW  .ended committing start=\(start) end=\(current)")
                finishRect(from: start, to: current)
            }
        case .cancelled, .failed:
            startPoint = nil
            previewBox.isHidden = true
            print("🎨DRAW  .cancelled/failed cleared")
        default:
            break
        }
    }

    private func stateName(_ s: UIGestureRecognizer.State) -> String {
        switch s {
        case .possible: return "possible"
        case .began: return "began"
        case .changed: return "changed"
        case .ended: return "ended"
        case .cancelled: return "cancelled"
        case .failed: return "failed"
        case .recognized: return "recognized"
        @unknown default: return "?"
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
        guard viewRect.width > 20, viewRect.height > 12 else {
            print("🎨DRAW finishRect rejected — rect too small \(viewRect)")
            return
        }
        guard let pdfView, let doc = pdfView.document else {
            print("🎨DRAW finishRect rejected — no pdfView/document")
            return
        }
        guard let page = pdfView.page(for: start, nearest: true) else {
            print("🎨DRAW finishRect rejected — no page at point")
            return
        }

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
        guard clipped.width > 4, clipped.height > 4 else {
            print("🎨DRAW finishRect rejected — clipped too small \(clipped)")
            return
        }
        let pageIndex = doc.index(for: page)
        print("🎨DRAW finishRect commit pageIndex=\(pageIndex) rect=\(clipped)")
        onRectangleFinished?(pageIndex, clipped)
    }
}
