import SwiftUI
import PDFKit
import UIKit

/// PDF reader with segment rectangles drawn directly by a SegmentHighlightPage
/// subclass — far more reliable than PDFAnnotation on iPadOS.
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

    /// Strong reference — PDFDocument holds the delegate weakly.
    private let pageDelegate = SegmentHighlightDocumentDelegate()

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

        // PDFKit posts PDFViewDocumentChanged / PDFViewPageChanged /
        // PDFViewScaleChanged when it (re)builds its internal view
        // hierarchy. Re-apply our touch policy on those events so
        // two-finger-pan survives rebuilds.
        let nc = NotificationCenter.default
        nc.addObserver(self,
                       selector: #selector(pdfViewDidRebuild(_:)),
                       name: .PDFViewDocumentChanged,
                       object: pdfView)
        nc.addObserver(self,
                       selector: #selector(pdfViewDidRebuild(_:)),
                       name: .PDFViewPageChanged,
                       object: pdfView)
        nc.addObserver(self,
                       selector: #selector(pdfViewDidRebuild(_:)),
                       name: .PDFViewScaleChanged,
                       object: pdfView)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func load(pdfFilename: String,
              segments: [Segment],
              selectedSegmentId: UUID?,
              drawingEnabled: Bool) {
        if currentFilename != pdfFilename {
            currentFilename = pdfFilename
            let url = PDFFileManager.shared.url(for: pdfFilename)
            let doc = PDFDocument(url: url)
            // MUST set the delegate before assigning the document to pdfView,
            // so PDFKit uses our SegmentHighlightPage class for each page.
            doc?.delegate = pageDelegate
            pdfView.document = doc
            // PDFKit lazily builds its internal UIScrollView after the
            // document is assigned — a synchronous applyScrollTouchPolicy()
            // below can hit a scroll view that PDFKit is about to replace,
            // so re-apply on the next run loop turn. See b7bbf16.
            DispatchQueue.main.async { [weak self] in
                self?.applyScrollTouchPolicy()
            }
        }
        currentSegments = segments
        currentSelectedId = selectedSegmentId
        self.drawingEnabled = drawingEnabled
        drawingView.isHidden = !drawingEnabled
        applyScrollTouchPolicy()
        syncPageOverlays()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Idempotent: just sets minimumNumberOfTouches on the current scroll
        // view's pan recognizer. PDFKit may rebuild scroll internals on
        // rotation / scale change, so re-apply on every layout pass.
        applyScrollTouchPolicy()
    }

    @objc private func pdfViewDidRebuild(_ note: Notification) {
        // PDFKit can rebuild its internal scroll view on document / page /
        // scale changes; re-apply on the next run loop turn so we catch the
        // new scroll view after the rebuild settles.
        DispatchQueue.main.async { [weak self] in
            self?.applyScrollTouchPolicy()
        }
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

    // MARK: - Page overlay sync

    private func syncPageOverlays() {
        guard let document = pdfView.document else { return }

        // Clear all pages' overlays.
        for pageIndex in 0..<document.pageCount {
            if let page = document.page(at: pageIndex) as? SegmentHighlightPage {
                page.overlays = []
            }
        }

        // Apply overlays for each segment bound.
        for segment in currentSegments {
            let color = statusColor(for: segment.status)
            let isSelected = segment.id == currentSelectedId
            for bounds in segment.bounds {
                guard bounds.pageIndex >= 0,
                      bounds.pageIndex < document.pageCount,
                      let page = document.page(at: bounds.pageIndex) as? SegmentHighlightPage else { continue }
                page.overlays.append(SegmentHighlightPage.Overlay(
                    segmentId: segment.id,
                    rect: bounds.rect,
                    color: color,
                    isSelected: isSelected
                ))
            }
        }

        // Force PDFView to redraw the page views. PDFKit caches page renders,
        // so just calling setNeedsDisplay on pdfView isn't enough — we need
        // to invalidate the per-page cached rendering too. The cheapest way
        // is to toggle the displayBox briefly (forces a page layout pass).
        pdfView.layoutDocumentView()
        pdfView.setNeedsDisplay()
        forEachSubview(in: pdfView) { $0.setNeedsDisplay() }
    }

    private func forEachSubview(in view: UIView, _ body: (UIView) -> Void) {
        body(view)
        for sub in view.subviews { forEachSubview(in: sub, body) }
    }

    private func statusColor(for status: SegmentStatus) -> UIColor {
        // Hi-fi mapping — active segments show in the Guided module hue
        // (most segments are drilled there); maintenance segments show in
        // the Free practice hue; archived segments go grey.
        switch status {
        case .active:      return UIColor(Color.ppGuided)
        case .maintenance: return UIColor(Color.ppFree)
        case .archived:    return UIColor(ppHex: 0x8A92A0)  // ppTert
        }
    }

    // MARK: - Tap hit-testing

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let location = recognizer.location(in: self)
        guard let page = pdfView.page(for: location, nearest: true) else { return }
        let pdfLocation = pdfView.convert(location, to: page)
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
