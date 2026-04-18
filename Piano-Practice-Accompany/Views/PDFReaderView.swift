import SwiftUI
import PDFKit
import UIKit

/// PDF reader with segment rectangles rendered as PDFAnnotationSquare
/// objects attached to the in-memory PDFDocument. PDFKit handles scroll,
/// zoom, and rotation natively.
///
/// When `drawingEnabled` is true, a PDFDrawingView overlay captures
/// 1-finger pans for drawing rectangles. Multi-touch passes through to
/// PDFView via hit-testing so two-finger-pan / pinch still work.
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
        drawingView.pdfView = pdfView
        drawingView.onRectangleFinished = { [weak self] pageIndex, rect in
            self?.coordinator?.onRectangleDrawn(pageIndex, rect)
        }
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
        print("🎨DRAW Container.load file=\(pdfFilename) segs=\(segments.count) drawing=\(drawingEnabled) selfBounds=\(bounds)")
        if currentFilename != pdfFilename {
            currentFilename = pdfFilename
            let url = PDFFileManager.shared.url(for: pdfFilename)
            pdfView.document = PDFDocument(url: url)
            annotationMap.removeAll()
            DispatchQueue.main.async { [weak self] in
                self?.applyScrollTouchPolicy()
                self?.syncAnnotations()
                self?.nudgeAnnotationDisplay()
            }
        }
        currentSegments = segments
        currentSelectedId = selectedSegmentId
        self.drawingEnabled = drawingEnabled
        drawingView.isHidden = !drawingEnabled
        print("🎨DRAW  drawingView frame=\(drawingView.frame) hidden=\(drawingView.isHidden) userInteract=\(drawingView.isUserInteractionEnabled) superview=\(drawingView.superview != nil)")
        applyScrollTouchPolicy()
        syncAnnotations()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyScrollTouchPolicy()
        print("🎨DRAW Container.layoutSubviews bounds=\(bounds) pdfFrame=\(pdfView.frame) drawFrame=\(drawingView.frame) drawHidden=\(drawingView.isHidden)")
    }

    private func applyScrollTouchPolicy() {
        let minTouches = drawingEnabled ? 2 : 1
        var count = 0
        forEachScrollView(in: pdfView) { scroll in
            scroll.panGestureRecognizer.minimumNumberOfTouches = minTouches
            count += 1
        }
        print("🎨DRAW applyScrollTouchPolicy minTouches=\(minTouches) scrollViewsFound=\(count)")
    }

    private func forEachScrollView(in view: UIView, _ body: (UIScrollView) -> Void) {
        if let scroll = view as? UIScrollView { body(scroll) }
        for sub in view.subviews { forEachScrollView(in: sub, body) }
    }

    // MARK: - Annotation sync

    private func syncAnnotations() {
        guard let document = pdfView.document else {
            print("🎨DRAW syncAnnotations skipped — no document")
            return
        }
        let wantedIds = Set(currentSegments.map { $0.id })
        var removed = 0
        var added = 0

        for (id, annots) in annotationMap where !wantedIds.contains(id) {
            for a in annots { a.page?.removeAnnotation(a); removed += 1 }
            annotationMap.removeValue(forKey: id)
        }

        for segment in currentSegments {
            if let existing = annotationMap[segment.id] {
                for a in existing { a.page?.removeAnnotation(a); removed += 1 }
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
                added += 1
            }
            annotationMap[segment.id] = newAnnots
        }

        print("🎨DRAW syncAnnotations segs=\(currentSegments.count) added=\(added) removed=\(removed)")
        nudgeAnnotationDisplay()
    }

    /// PDFKit's singlePageContinuous mode doesn't always redraw after
    /// `addAnnotation` — force the issue with a layout pass plus an async
    /// second pass after the current run loop completes.
    private func nudgeAnnotationDisplay() {
        pdfView.layoutDocumentView()
        pdfView.setNeedsDisplay()
        DispatchQueue.main.async { [weak self] in
            self?.pdfView.layoutDocumentView()
            self?.pdfView.setNeedsDisplay()
        }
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
        true
    }
}
