import SwiftUI
import PDFKit
import UIKit

/// PDF rendering focused on a single segment's bounds. Uses
/// SegmentHighlightPage to draw the focus rectangle directly into the
/// page's native render cycle — PDFKit handles scroll / zoom / rotation
/// with no custom coordinate tracking.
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
    private var currentFilename: String?
    private var currentPageIndex: Int?
    private var currentRect: CGRect?

    private let pageDelegate = SegmentHighlightDocumentDelegate()
    private let focusSegmentId = UUID()  // stable sentinel; content of hit-test doesn't matter here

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
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .vertical
        pdfView.displayBox = .mediaBox
        pdfView.minScaleFactor = 0.2
        pdfView.maxScaleFactor = 5
        addSubview(pdfView)
        NSLayoutConstraint.activate([
            pdfView.leadingAnchor.constraint(equalTo: leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: trailingAnchor),
            pdfView.topAnchor.constraint(equalTo: topAnchor),
            pdfView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(resetZoom))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    func load(filename: String, pageIndex: Int, focusRect: CGRect) {
        let needsReload = (currentFilename != filename)
        let needsRefocus = needsReload || currentPageIndex != pageIndex || currentRect != focusRect
        if needsReload {
            let url = PDFFileManager.shared.url(for: filename)
            let doc = PDFDocument(url: url)
            doc?.delegate = pageDelegate
            pdfView.document = doc
            currentFilename = filename
        }
        if needsRefocus {
            currentPageIndex = pageIndex
            currentRect = focusRect
            refreshHighlight()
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
        let dest = PDFDestination(page: page, at: CGPoint(x: rect.midX, y: rect.midY))
        pdfView.go(to: dest)
    }

    private func refreshHighlight() {
        guard let doc = pdfView.document,
              let idx = currentPageIndex,
              idx >= 0, idx < doc.pageCount,
              let rect = currentRect else { return }
        // Clear overlays on every page of this focused document.
        for pageIndex in 0..<doc.pageCount {
            if let page = doc.page(at: pageIndex) as? SegmentHighlightPage {
                page.overlays = []
            }
        }
        // Apply the single focus overlay to the target page.
        if let page = doc.page(at: idx) as? SegmentHighlightPage {
            page.overlays = [
                SegmentHighlightPage.Overlay(
                    segmentId: focusSegmentId,
                    rect: rect,
                    color: .systemBlue,
                    isSelected: false
                )
            ]
        }
        pdfView.layoutDocumentView()
        pdfView.setNeedsDisplay()
    }

    private var lastFocusSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastFocusSize {
            lastFocusSize = bounds.size
            DispatchQueue.main.async { [weak self] in
                self?.focus()
            }
        }
    }
}
