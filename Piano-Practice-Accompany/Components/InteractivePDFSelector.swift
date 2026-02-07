import SwiftUI
import PDFKit

/// Interactive PDF viewer with selection capability using PDF coordinates
class InteractivePDFView: PDFViewWithAnnotation {
    var onSelectionChanged: ((BarSelection?) -> Void)?
    var isSelectionMode: Bool = true

    private var dragStartPoint: CGPoint?
    private var dragLayer: CAShapeLayer?

    override init(pdfURL: URL) {
        super.init(pdfURL: pdfURL)
        setupGestureRecognizer()
        disableScrolling()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupGestureRecognizer() {
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panGesture.maximumNumberOfTouches = 1
        panGesture.delegate = self
        addGestureRecognizer(panGesture)
    }

    private func disableScrolling() {
        // Disable scrolling by finding and disabling scroll views
        for subview in subviews {
            if let scrollView = subview as? UIScrollView {
                scrollView.isScrollEnabled = false
            }
        }
    }

    // Allow pan gesture to work simultaneously with zoom gestures only
    override func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Allow simultaneous recognition with pinch (zoom) gestures
        return otherGestureRecognizer is UIPinchGestureRecognizer
    }

    func goToNextPage() {
        guard let currentPage = self.currentPage,
              let document = self.document else {
            return
        }
        let currentIndex = document.index(for: currentPage)
        guard currentIndex < document.pageCount - 1 else {
            return
        }
        if let nextPage = document.page(at: currentIndex + 1) {
            self.go(to: nextPage)
        }
    }

    func goToPreviousPage() {
        guard let currentPage = self.currentPage,
              let document = self.document else {
            return
        }
        let currentIndex = document.index(for: currentPage)
        guard currentIndex > 0 else {
            return
        }
        if let prevPage = document.page(at: currentIndex - 1) {
            self.go(to: prevPage)
        }
    }

    var currentPageNumber: Int {
        guard let currentPage = self.currentPage,
              let document = self.document else {
            return 1
        }
        return (document.index(for: currentPage) ?? 0) + 1
    }

    var totalPages: Int {
        return self.document?.pageCount ?? 0
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard isSelectionMode else { return }

        let locationInView = gesture.location(in: self)

        switch gesture.state {
        case .began:
            dragStartPoint = locationInView
            dragLayer?.removeFromSuperlayer()
            dragLayer = nil

        case .changed:
            guard let startPoint = dragStartPoint else { return }
            updateDragLayer(from: startPoint, to: locationInView)

        case .ended, .cancelled:
            guard let startPoint = dragStartPoint,
                  let page = currentPage ?? document?.page(at: 0) else {
                dragLayer?.removeFromSuperlayer()
                dragLayer = nil
                dragStartPoint = nil
                return
            }

            // Convert view coordinates to PDF coordinates
            let pdfStart = convert(startPoint, to: page)
            let pdfEnd = convert(locationInView, to: page)

            // Create rectangle in PDF coordinate space
            let minX = min(pdfStart.x, pdfEnd.x)
            let minY = min(pdfStart.y, pdfEnd.y)
            let maxX = max(pdfStart.x, pdfEnd.x)
            let maxY = max(pdfStart.y, pdfEnd.y)

            let pdfRect = CGRect(
                x: minX,
                y: minY,
                width: maxX - minX,
                height: maxY - minY
            )

            // Only save if rectangle is reasonably sized
            if pdfRect.width > 10 && pdfRect.height > 10 {
                let pageIndex = document?.index(for: page) ?? 0
                let selection = BarSelection(pageIndex: pageIndex, rect: pdfRect)
                onSelectionChanged?(selection)
            }

            dragLayer?.removeFromSuperlayer()
            dragLayer = nil
            dragStartPoint = nil

        default:
            break
        }
    }

    private func updateDragLayer(from start: CGPoint, to end: CGPoint) {
        dragLayer?.removeFromSuperlayer()

        let rect = CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )

        let layer = CAShapeLayer()
        layer.path = UIBezierPath(
            roundedRect: rect,
            cornerRadius: CGFloat(DesignTokens.Radius.sm)
        ).cgPath
        layer.fillColor = UIColor(DesignTokens.Colors.accentPrimary).withAlphaComponent(0.15).cgColor
        layer.strokeColor = UIColor(DesignTokens.Colors.accentPrimary).cgColor
        layer.lineWidth = 2
        layer.lineDashPattern = [6, 3] // Dashed line for selection in progress

        self.layer.addSublayer(layer)
        dragLayer = layer
    }
}

/// Interactive PDF viewer that allows users to select bars by dragging (legacy - kept for compatibility)
struct InteractivePDFSelector: UIViewRepresentable {
    let pdfURL: URL
    @Binding var selection: BarSelection?
    var isSelectionMode: Bool = true

    func makeUIView(context: Context) -> InteractivePDFView {
        let pdfView = InteractivePDFView(pdfURL: pdfURL)
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .horizontal
        pdfView.backgroundColor = .white
        pdfView.isSelectionMode = isSelectionMode

        // Enable zoom and user interaction
        pdfView.isUserInteractionEnabled = true
        pdfView.minScaleFactor = pdfView.scaleFactorForSizeToFit
        pdfView.maxScaleFactor = 4.0

        pdfView.setBarSelection(selection)
        pdfView.onSelectionChanged = { newSelection in
            selection = newSelection
        }

        return pdfView
    }

    func updateUIView(_ pdfView: InteractivePDFView, context: Context) {
        pdfView.isSelectionMode = isSelectionMode
        if context.coordinator.previousSelection != selection {
            pdfView.setBarSelection(selection)
            context.coordinator.previousSelection = selection
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var previousSelection: BarSelection?
    }
}

#Preview {
    if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
        InteractivePDFSelector(
            pdfURL: pdfURL,
            selection: .constant(.chopinBars12_14),
            isSelectionMode: true
        )
        .frame(height: 520)
        .padding()
        .background(DesignTokens.Colors.bgPrimary)
    }
}
