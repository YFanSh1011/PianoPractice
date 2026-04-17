import SwiftUI
import PDFKit
import UIKit

/// PDF rendering focused on a single segment's bounds. Used during drills.
struct FocusedPDFView: UIViewRepresentable {
    let pdfFilename: String
    let pageIndex: Int
    let focusRect: CGRect

    func makeUIView(context: Context) -> FocusedPDFContainer {
        FocusedPDFContainer()
    }

    func updateUIView(_ view: FocusedPDFContainer, context: Context) {
        view.load(filename: pdfFilename, pageIndex: pageIndex, focusRect: focusRect)
    }
}

final class FocusedPDFContainer: UIView {
    private let pdfView = PDFView()
    private let overlay = SingleRectOverlay()
    private var currentFilename: String?
    private var currentPageIndex: Int?
    private var currentRect: CGRect?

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
        pdfView.backgroundColor = .systemBackground
        pdfView.autoScales = false
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .vertical
        pdfView.minScaleFactor = 0.2
        pdfView.maxScaleFactor = 5
        addSubview(pdfView)
        NSLayoutConstraint.activate([
            pdfView.leadingAnchor.constraint(equalTo: leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: trailingAnchor),
            pdfView.topAnchor.constraint(equalTo: topAnchor),
            pdfView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.isUserInteractionEnabled = false
        overlay.backgroundColor = .clear
        addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlay.topAnchor.constraint(equalTo: topAnchor),
            overlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(syncOverlay),
                                               name: .PDFViewScaleChanged,
                                               object: pdfView)
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(syncOverlay),
                                               name: .PDFViewPageChanged,
                                               object: pdfView)

        pdfView.subviews.forEach { v in
            (v as? UIScrollView)?.delegate = self
        }

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(resetZoom))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    func load(filename: String, pageIndex: Int, focusRect: CGRect) {
        let needsReload = (currentFilename != filename)
        let needsRefocus = needsReload || currentPageIndex != pageIndex || currentRect != focusRect
        if needsReload {
            let url = PDFFileManager.shared.url(for: filename)
            pdfView.document = PDFDocument(url: url)
            currentFilename = filename
        }
        if needsRefocus {
            currentPageIndex = pageIndex
            currentRect = focusRect
            DispatchQueue.main.async { [weak self] in
                self?.focus()
            }
        }
    }

    @objc private func resetZoom() {
        focus()
    }

    private func focus() {
        guard let doc = pdfView.document,
              let idx = currentPageIndex,
              idx >= 0, idx < doc.pageCount,
              let page = doc.page(at: idx),
              let rect = currentRect else { return }
        pdfView.go(to: page)
        let pageBounds = page.bounds(for: .mediaBox)
        let padded = rect.insetBy(dx: -rect.width * 0.2, dy: -rect.height * 0.3)
            .intersection(pageBounds)
        let viewSize = pdfView.bounds.size
        guard viewSize.width > 0 && viewSize.height > 0 else { return }
        let scaleX = viewSize.width / padded.width
        let scaleY = viewSize.height / padded.height
        let scale = min(scaleX, scaleY)
        pdfView.scaleFactor = max(pdfView.minScaleFactor, min(pdfView.maxScaleFactor, scale))

        // Scroll to center of the rect
        let pagePoint = CGPoint(x: padded.midX, y: padded.midY)
        let dest = PDFDestination(page: page, at: pagePoint)
        dest.zoom = pdfView.scaleFactor
        pdfView.go(to: dest)

        syncOverlay()
    }

    @objc private func syncOverlay() {
        guard let doc = pdfView.document,
              let idx = currentPageIndex,
              idx >= 0, idx < doc.pageCount,
              let page = doc.page(at: idx),
              let rect = currentRect else {
            overlay.targetRect = nil
            overlay.setNeedsDisplay()
            return
        }
        let tl = pdfView.convert(CGPoint(x: rect.minX, y: rect.maxY), from: page)
        let br = pdfView.convert(CGPoint(x: rect.maxX, y: rect.minY), from: page)
        let viewRect = CGRect(
            x: min(tl.x, br.x),
            y: min(tl.y, br.y),
            width: abs(br.x - tl.x),
            height: abs(br.y - tl.y)
        )
        overlay.targetRect = viewRect
        overlay.setNeedsDisplay()
    }

    private var lastFocusSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        // Only refocus when the container's size actually changed, to avoid
        // a feedback loop with PDFView's own internal layout passes.
        if bounds.size != lastFocusSize {
            lastFocusSize = bounds.size
            DispatchQueue.main.async { [weak self] in
                self?.focus()
            }
        }
    }
}

extension FocusedPDFContainer: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) { syncOverlay() }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { syncOverlay() }
}

final class SingleRectOverlay: UIView {
    var targetRect: CGRect?

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), let target = targetRect else { return }
        ctx.setFillColor(UIColor.systemBlue.withAlphaComponent(0.15).cgColor)
        ctx.setStrokeColor(UIColor.systemBlue.withAlphaComponent(0.8).cgColor)
        ctx.setLineWidth(2)
        ctx.fill(target)
        ctx.stroke(target)
    }
}
