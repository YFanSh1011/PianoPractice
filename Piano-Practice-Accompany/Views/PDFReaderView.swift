import SwiftUI
import PDFKit
import UIKit

/// Displays a PDF with segment rectangles overlaid. When `drawingEnabled`
/// is true, one-finger drag on the PDF produces a rectangle in PDF-page
/// coordinates and invokes `onRectangleDrawn`.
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

/// UIView subclass that hosts a PDFView + overlay layer. Custom gesture
/// recognition uses the coordinator closures above.
final class PDFReaderContainerView: UIView {
    weak var coordinator: PDFReaderView.Coordinator?

    private let pdfView = PDFView()
    private let overlayView = PDFSegmentOverlayView()
    private let drawingView = PDFDrawingView()

    private var currentFilename: String?
    private var currentSegments: [Segment] = []
    private var currentSelectedId: UUID?
    private var drawingEnabled = false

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

        overlayView.translatesAutoresizingMaskIntoConstraints = false
        overlayView.backgroundColor = .clear
        overlayView.isUserInteractionEnabled = false
        addSubview(overlayView)
        NSLayoutConstraint.activate([
            overlayView.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlayView.topAnchor.constraint(equalTo: topAnchor),
            overlayView.bottomAnchor.constraint(equalTo: bottomAnchor)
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

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshOverlay),
            name: Notification.Name.PDFViewPageChanged,
            object: pdfView
        )
        // Refresh when scrolling/zooming changes layout
        pdfView.subviews.forEach { sv in
            if let scroll = sv as? UIScrollView {
                scroll.delegate = self
            }
        }
    }

    func load(pdfFilename: String,
              segments: [Segment],
              selectedSegmentId: UUID?,
              drawingEnabled: Bool) {
        if currentFilename != pdfFilename {
            currentFilename = pdfFilename
            let url = PDFFileManager.shared.url(for: pdfFilename)
            pdfView.document = PDFDocument(url: url)
            DispatchQueue.main.async { [weak self] in
                self?.refreshOverlay()
            }
        }
        currentSegments = segments
        currentSelectedId = selectedSegmentId
        self.drawingEnabled = drawingEnabled
        drawingView.isHidden = !drawingEnabled
        drawingView.isUserInteractionEnabled = drawingEnabled
        refreshOverlay()
    }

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

    @objc private func refreshOverlay() {
        overlayView.update(
            pdfView: pdfView,
            segments: currentSegments,
            selectedSegmentId: currentSelectedId
        )
        drawingView.pdfView = pdfView
        drawingView.update()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        DispatchQueue.main.async { [weak self] in
            self?.refreshOverlay()
        }
    }
}

extension PDFReaderContainerView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

extension PDFReaderContainerView: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) { refreshOverlay() }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { refreshOverlay() }
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { refreshOverlay() }
    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { refreshOverlay() }
}
