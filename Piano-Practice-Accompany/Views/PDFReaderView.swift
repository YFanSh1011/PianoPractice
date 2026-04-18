import SwiftUI
import PDFKit
import UIKit

/// PDF reader with segment rectangles rendered as PDFAnnotationSquare
/// objects attached to the in-memory PDFDocument. PDFKit handles scroll,
/// zoom, and rotation natively — no custom coordinate tracking needed.
///
/// When `drawingEnabled` is true, a transparent drag-to-draw view on top
/// captures the in-progress rectangle and reports PDF-space coordinates.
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

    /// Maps segment id → the annotations we added for it (one per bounds entry).
    /// Held in our state so we can surgically remove/update when segments change.
    private var annotationMap: [UUID: [PDFAnnotation]] = [:]

    private var tapRecognizer: UITapGestureRecognizer!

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
        drawingView.backgroundColor = .clear
        drawingView.isHidden = true
        drawingView.onRectangleFinished = { [weak self] pageIndex, rect in
            self?.coordinator?.onRectangleDrawn(pageIndex, rect)
        }
        drawingView.pdfView = pdfView
        addSubview(drawingView)
        NSLayoutConstraint.activate([
            drawingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            drawingView.trailingAnchor.constraint(equalTo: trailingAnchor),
            drawingView.topAnchor.constraint(equalTo: topAnchor),
            drawingView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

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
            // PDFKit re-creates its scroll view on document load, so re-apply
            // the touch-count policy after the async hand-off.
            DispatchQueue.main.async { [weak self] in
                self?.applyScrollTouchPolicy()
            }
        }
        currentSegments = segments
        currentSelectedId = selectedSegmentId
        self.drawingEnabled = drawingEnabled
        drawingView.isHidden = !drawingEnabled
        drawingView.isUserInteractionEnabled = drawingEnabled
        drawingView.pdfView = pdfView
        applyScrollTouchPolicy()
        syncAnnotations()
    }

    /// In drawing mode, one finger should draw rectangles and two fingers
    /// should pan the PDF. We achieve this by forcing PDFKit's internal
    /// scroll view's pan recognizer to require 2 touches while drawing is
    /// on, and restoring 1-touch pan when drawing is off. Pinch-zoom uses a
    /// separate recognizer and is untouched.
    private func applyScrollTouchPolicy() {
        let minTouches = drawingEnabled ? 2 : 1
        forEachScrollView(in: pdfView) { scroll in
            scroll.panGestureRecognizer.minimumNumberOfTouches = minTouches
            // Leave maximumNumberOfTouches alone — its default is UINT_MAX
            // which is what we want so 2+ fingers still pans.
        }
    }

    private func forEachScrollView(in view: UIView, _ body: (UIScrollView) -> Void) {
        if let scroll = view as? UIScrollView { body(scroll) }
        for sub in view.subviews { forEachScrollView(in: sub, body) }
    }

    // MARK: - Annotation sync

    private func syncAnnotations() {
        guard let document = pdfView.document else { return }

        // Collect the set of segment ids we want to keep.
        let wantedIds = Set(currentSegments.map { $0.id })

        // Remove annotations for segments that no longer exist.
        for (id, annots) in annotationMap where !wantedIds.contains(id) {
            for a in annots { a.page?.removeAnnotation(a) }
            annotationMap.removeValue(forKey: id)
        }

        // Upsert each segment's annotations. Simple strategy: wipe and redraw
        // per segment — keeps the style update path trivial.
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
    }

    private func makeAnnotation(for segment: Segment,
                                bounds: CGRect,
                                isSelected: Bool) -> PDFAnnotation {
        let annotation = PDFAnnotation(bounds: bounds, forType: .square, withProperties: nil)
        let color = statusColor(for: segment.status)
        // In drawing mode we want existing segments to stand out clearly so
        // the user can see where they'd overlap; bump their opacity.
        let baseFill: CGFloat = drawingEnabled ? 0.28 : 0.2
        let selectedFill: CGFloat = 0.4
        let baseStroke: CGFloat = drawingEnabled ? 0.95 : 0.85
        annotation.color = color.withAlphaComponent(isSelected ? 1.0 : baseStroke)
        annotation.interiorColor = color.withAlphaComponent(isSelected ? selectedFill : baseFill)
        let border = PDFBorder()
        border.lineWidth = isSelected ? 3 : (drawingEnabled ? 2.5 : 2)
        border.style = .solid
        annotation.border = border
        // Stash the segment id so we can recover it from hit-tests.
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

    // MARK: - Hit testing

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let location = recognizer.location(in: self)
        guard let page = pdfView.page(for: location, nearest: true) else { return }
        let pdfLocation = pdfView.convert(location, to: page)
        // Prefer PDFKit's own hit-test so we pick up the annotation the user sees.
        if let annot = page.annotation(at: pdfLocation),
           let name = annot.userName,
           let id = UUID(uuidString: name) {
            coordinator?.onTapSegment(id)
            return
        }
        // Fallback: contains-check against stored bounds (handles very thin
        // annotations where PDFKit's hit region may miss).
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
        true
    }
}
