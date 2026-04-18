import SwiftUI
import PDFKit
import UIKit

/// PDF rendering focused on a single segment's bounds. Used during drills
/// and in the Piece surface's Browse gallery. The highlight is drawn as a
/// PDFAnnotationSquare attached to the page, so PDFKit handles all
/// scroll/zoom/rotation — no custom coordinate tracking.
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
    private var highlightAnnotation: PDFAnnotation?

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
            pdfView.document = PDFDocument(url: url)
            currentFilename = filename
            highlightAnnotation = nil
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
        // Remove any prior annotation.
        if let old = highlightAnnotation {
            old.page?.removeAnnotation(old)
            highlightAnnotation = nil
        }
        guard let doc = pdfView.document,
              let idx = currentPageIndex,
              idx >= 0, idx < doc.pageCount,
              let page = doc.page(at: idx),
              let rect = currentRect else { return }
        let annotation = PDFAnnotation(bounds: rect, forType: .square, withProperties: nil)
        annotation.color = UIColor.systemBlue.withAlphaComponent(0.9)
        annotation.interiorColor = UIColor.systemBlue.withAlphaComponent(0.2)
        let border = PDFBorder()
        border.lineWidth = 2
        border.style = .solid
        annotation.border = border
        page.addAnnotation(annotation)
        highlightAnnotation = annotation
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
