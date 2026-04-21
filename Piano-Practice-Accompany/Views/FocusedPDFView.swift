import SwiftUI
import PDFKit
import UIKit

/// PDF rendering focused on a single segment's bounds. Uses
/// SegmentHighlightPage to draw the focus rectangle directly into the
/// page's native render cycle — PDFKit handles scroll / zoom / rotation
/// with no custom coordinate tracking.
///
/// Multi-region segments: pass the full `allRegions` list so every
/// rectangle is drawn simultaneously. `pageIndex` + `focusRect` drive
/// which region the view scrolls to center on (typically the current
/// chevron target); they also serve as the sole highlight when
/// `allRegions` is empty (single-region / legacy callers).
struct FocusedPDFView: UIViewRepresentable {
    let pdfFilename: String
    let pageIndex: Int
    let focusRect: CGRect
    var allRegions: [SegmentBounds] = []

    func makeUIView(context: Context) -> FocusedPDFContainer {
        FocusedPDFContainer()
    }

    func updateUIView(_ view: FocusedPDFContainer, context: Context) {
        view.load(filename: pdfFilename,
                  pageIndex: pageIndex,
                  focusRect: focusRect,
                  allRegions: allRegions)
    }
}

final class FocusedPDFContainer: UIView {
    private let pdfView = PDFView()
    private var currentFilename: String?
    private var currentPageIndex: Int?
    private var currentRect: CGRect?
    private var currentRegions: [SegmentBounds] = []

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

    func load(filename: String,
              pageIndex: Int,
              focusRect: CGRect,
              allRegions: [SegmentBounds]) {
        let needsReload = (currentFilename != filename)
        let needsRefocus = needsReload
            || currentPageIndex != pageIndex
            || currentRect != focusRect
            || currentRegions != allRegions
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
            currentRegions = allRegions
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
        // Draw every region of the active segment so multi-region
        // phrases appear as one unit (see edit-mode pattern in
        // PDFReaderView.syncPageOverlays). All regions use the same
        // color / weight — current-region emphasis is handled by the
        // scroll target in `focus()`, not by visual dimming.
        if !currentRegions.isEmpty {
            for bounds in currentRegions {
                guard bounds.pageIndex >= 0,
                      bounds.pageIndex < doc.pageCount,
                      let page = doc.page(at: bounds.pageIndex) as? SegmentHighlightPage else {
                    continue
                }
                page.overlays.append(
                    SegmentHighlightPage.Overlay(
                        segmentId: focusSegmentId,
                        rect: bounds.rect,
                        color: .systemBlue,
                        isSelected: false
                    )
                )
            }
        } else if let page = doc.page(at: idx) as? SegmentHighlightPage {
            // Legacy single-region path: draw the focus rect alone.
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
