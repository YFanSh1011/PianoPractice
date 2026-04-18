import SwiftUI
import PDFKit
import UIKit

/// PDF reader with segment rectangles rendered as PDFAnnotationSquare
/// objects attached to the in-memory PDFDocument. PDFKit handles scroll,
/// zoom, and rotation natively.
///
/// When `drawingEnabled` is true, a 1-finger pan on the container draws a
/// rectangle (shown as a CAShapeLayer preview on a non-interactive sibling
/// view); 2-finger pan reaches PDFView's internal scroll for panning.
struct PDFReaderView: UIViewRepresentable {
    let pdfFilename: String
    let segments: [Segment]
    let selectedSegmentId: UUID?
    let drawingEnabled: Bool
    let extendingSegmentId: UUID?
    let onTapSegment: (UUID) -> Void
    let onRectangleDrawn: (Int, CGRect) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onRectangleDrawn: onRectangleDrawn, onTapSegment: onTapSegment)
    }

    func makeUIView(context: Context) -> PDFReaderContainerView {
        let container = PDFReaderContainerView()
        container.coordinator = context.coordinator
        return container
    }

    func updateUIView(_ container: PDFReaderContainerView, context: Context) {
        context.coordinator.onRectangleDrawn = onRectangleDrawn
        context.coordinator.onTapSegment = onTapSegment
        container.load(
            pdfFilename: pdfFilename,
            segments: segments,
            selectedSegmentId: selectedSegmentId,
            drawingEnabled: drawingEnabled
        )
    }

    final class Coordinator {
        var onRectangleDrawn: (Int, CGRect) -> Void
        var onTapSegment: (UUID) -> Void
        init(onRectangleDrawn: @escaping (Int, CGRect) -> Void,
             onTapSegment: @escaping (UUID) -> Void) {
            self.onRectangleDrawn = onRectangleDrawn
            self.onTapSegment = onTapSegment
        }
    }
}

final class PDFReaderContainerView: UIView {
    weak var coordinator: PDFReaderView.Coordinator?

    private let pdfView = PDFView()
    private let drawingView = PDFDrawingView()

    private var currentFilename: String?
    private var currentSegments: [Segment] = []
    private var currentSelectedId: UUID?
    private var drawingEnabled = false

    private var annotationMap: [UUID: [PDFAnnotation]] = [:]

    private var tapRecognizer: UITapGestureRecognizer!
    private var drawPanRecognizer: UIPanGestureRecognizer!
    private var drawStart: CGPoint?
    private var drawCurrent: CGPoint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        pdfView.translatesAutoresizingMaskIntoConstraints = false
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.displayBox = .mediaBox
        pdfView.backgroundColor = .secondarySystemBackground
        pdfView.usePageViewController(false)
        addSubview(pdfView)
        NSLayoutConstraint.activate([
            pdfView.leadingAnchor.constraint(equalTo: leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: trailingAnchor),
            pdfView.topAnchor.constraint(equalTo: topAnchor),
            pdfView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        drawingView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(drawingView)
        NSLayoutConstraint.activate([
            drawingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            drawingView.trailingAnchor.constraint(equalTo: trailingAnchor),
            drawingView.topAnchor.constraint(equalTo: topAnchor),
            drawingView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        // Single-finger pan lives on the container so multi-touch can pass
        // through to PDFView's internal scroll (which we configure to
        // require 2 touches during drawing).
        drawPanRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handleDrawPan(_:)))
        drawPanRecognizer.minimumNumberOfTouches = 1
        drawPanRecognizer.maximumNumberOfTouches = 1
        drawPanRecognizer.delegate = self
        drawPanRecognizer.isEnabled = false
        addGestureRecognizer(drawPanRecognizer)

        tapRecognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tapRecognizer.delegate = self
        addGestureRecognizer(tapRecognizer)
    }

    func load(pdfFilename: String,
              segments: [Segment],
              selectedSegmentId: UUID?,
              drawingEnabled: Bool) {
        if currentFilename != pdfFilename {
            currentFilename = pdfFilename
            let url = PDFFileManager.shared.url(for: pdfFilename)
            pdfView.document = PDFDocument(url: url)
            annotationMap.removeAll()
            DispatchQueue.main.async { [weak self] in
                self?.applyScrollTouchPolicy()
                self?.syncAnnotations()
            }
        }
        currentSegments = segments
        currentSelectedId = selectedSegmentId
        self.drawingEnabled = drawingEnabled
        drawPanRecognizer.isEnabled = drawingEnabled
        if !drawingEnabled {
            drawingView.clearPreview()
        }
        applyScrollTouchPolicy()
        syncAnnotations()
    }

    private func applyScrollTouchPolicy() {
        let minTouches = drawingEnabled ? 2 : 1
        forEachScrollView(in: pdfView) { scroll in
            scroll.panGestureRecognizer.minimumNumberOfTouches = minTouches
        }
    }

    private func forEachScrollView(in view: UIView, _ body: (UIScrollView) -> Void) {
        if let scroll = view as? UIScrollView { body(scroll) }
        for sub in view.subviews { forEachScrollView(in: sub, body) }
    }

    // MARK: - Annotation sync

    private func syncAnnotations() {
        guard let document = pdfView.document else { return }
        let wantedIds = Set(currentSegments.map { $0.id })

        for (id, annots) in annotationMap where !wantedIds.contains(id) {
            for a in annots { a.page?.removeAnnotation(a) }
            annotationMap.removeValue(forKey: id)
        }

        for segment in currentSegments {
            if let existing = annotationMap[segment.id] {
                for a in existing { a.page?.removeAnnotation(a) }
            }
            var newAnnots: [PDFAnnotation] = []
            for bounds in segment.bounds {
                guard bounds.pageIndex >= 0,
                      bounds.pageIndex < document.pageCount,
                      let page = document.page(at: bounds.pageIndex) else { continue }
                let annot = makeAnnotation(for: segment, bounds: bounds.rect,
                                           isSelected: segment.id == currentSelectedId)
                annot.contents = segment.name
                page.addAnnotation(annot)
                newAnnots.append(annot)
            }
            annotationMap[segment.id] = newAnnots
        }

        // Nudge PDFKit to redraw — annotations added via addAnnotation don't
        // always trigger an automatic refresh in singlePageContinuous mode.
        pdfView.layoutDocumentView()
    }

    private func makeAnnotation(for segment: Segment,
                                bounds: CGRect,
                                isSelected: Bool) -> PDFAnnotation {
        let annotation = PDFAnnotation(bounds: bounds, forType: .square, withProperties: nil)
        let color = statusColor(for: segment.status)
        let baseFill: CGFloat = drawingEnabled ? 0.28 : 0.2
        let selectedFill: CGFloat = 0.4
        let baseStroke: CGFloat = drawingEnabled ? 0.95 : 0.85
        annotation.color = color.withAlphaComponent(isSelected ? 1.0 : baseStroke)
        annotation.interiorColor = color.withAlphaComponent(isSelected ? selectedFill : baseFill)
        let border = PDFBorder()
        border.lineWidth = isSelected ? 3 : (drawingEnabled ? 2.5 : 2)
        border.style = .solid
        annotation.border = border
        annotation.shouldDisplay = true
        annotation.shouldPrint = false
        annotation.userName = segment.id.uuidString
        return annotation
    }

    private func statusColor(for status: SegmentStatus) -> UIColor {
        switch status {
        case .active: return .systemBlue
        case .maintenance: return .systemGreen
        case .archived: return .systemGray
        }
    }

    // MARK: - Draw pan handling

    @objc private func handleDrawPan(_ recognizer: UIPanGestureRecognizer) {
        guard drawingEnabled else { return }
        let point = recognizer.location(in: self)
        switch recognizer.state {
        case .began:
            drawStart = point
            drawCurrent = point
            drawingView.showPreview(rect: previewRect(from: point, to: point))
        case .changed:
            drawCurrent = point
            if let start = drawStart {
                drawingView.showPreview(rect: previewRect(from: start, to: point))
            }
        case .ended:
            defer {
                drawStart = nil
                drawCurrent = nil
                drawingView.clearPreview()
            }
            guard let start = drawStart, let end = drawCurrent else { return }
            commitRect(from: start, to: end)
        case .cancelled, .failed:
            drawStart = nil
            drawCurrent = nil
            drawingView.clearPreview()
        default:
            break
        }
    }

    private func previewRect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
    }

    private func commitRect(from start: CGPoint, to end: CGPoint) {
        let viewRect = previewRect(from: start, to: end)
        guard viewRect.width > 20, viewRect.height > 12 else { return }
        guard let doc = pdfView.document else { return }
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
        coordinator?.onRectangleDrawn(pageIndex, clipped)
    }

    // MARK: - Tap hit-testing

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let location = recognizer.location(in: self)
        guard let page = pdfView.page(for: location, nearest: true) else { return }
        let pdfLocation = pdfView.convert(location, to: page)
        if let annot = page.annotation(at: pdfLocation),
           let name = annot.userName,
           let id = UUID(uuidString: name) {
            coordinator?.onTapSegment(id)
            return
        }
        guard let doc = pdfView.document else { return }
        let pageIndex = doc.index(for: page)
        for segment in currentSegments {
            for bounds in segment.bounds where bounds.pageIndex == pageIndex {
                if bounds.rect.contains(pdfLocation) {
                    coordinator?.onTapSegment(segment.id)
                    return
                }
            }
        }
    }
}

extension PDFReaderContainerView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        // Allow our tap/draw to coexist with PDFKit's own pinch/scroll.
        true
    }
}
