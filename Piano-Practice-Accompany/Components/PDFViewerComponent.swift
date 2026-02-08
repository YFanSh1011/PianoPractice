import SwiftUI
import PDFKit

/// PDF viewer component using PDFKit with annotation-based highlighting
class PDFViewWithAnnotation: PDFView {
    private let originalPDFURL: URL
    private var workingDocument: PDFDocument?
    private var currentAnnotations: [PDFAnnotation] = []

    init(pdfURL: URL) {
        self.originalPDFURL = pdfURL
        super.init(frame: .zero)
        setupDocument()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupDocument() {
        workingDocument = PDFDocument(url: originalPDFURL)
        self.document = workingDocument
    }

    func setBarSelection(_ selection: BarSelection?) {
        // Remove all previous annotations
        clearAnnotations()

        // Add new annotation for each region
        guard let selection = selection,
              let document = workingDocument else {
            return
        }

        for region in selection.regions {
            guard let page = document.page(at: region.pageIndex) else { continue }

            let annotation = PDFAnnotation(
                bounds: region.rect,
                forType: .highlight,
                withProperties: nil
            )

            // Customize appearance to match design tokens
            annotation.color = UIColor(DesignTokens.Colors.highlightSoft)

            page.addAnnotation(annotation)
            currentAnnotations.append(annotation)
        }
    }

    private func clearAnnotations() {
        for annotation in currentAnnotations {
            annotation.page?.removeAnnotation(annotation)
        }
        currentAnnotations.removeAll()
    }

    func resetToOriginal() {
        clearAnnotations()
        setupDocument()
    }
}

/// PDF viewer component using PDFKit
struct PDFViewerComponent: UIViewRepresentable {
    let pdfURL: URL
    var barSelection: BarSelection?

    func makeUIView(context: Context) -> PDFViewWithAnnotation {
        let pdfView = PDFViewWithAnnotation(pdfURL: pdfURL)
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .horizontal
        pdfView.backgroundColor = UIColor(DesignTokens.Colors.bgPrimary)

        pdfView.setBarSelection(barSelection)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFViewWithAnnotation, context: Context) {
        // Only update if selection actually changed
        if context.coordinator.previousSelection != barSelection {
            pdfView.setBarSelection(barSelection)
            context.coordinator.previousSelection = barSelection
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var previousSelection: BarSelection?
    }
}

/// Simplified PDF viewer with music sheet styling
struct MusicSheetViewer: View {
    let pdfURL: URL
    var highlightedBars: String = ""
    var barSelection: BarSelection?

    var body: some View {
        PDFViewerComponent(pdfURL: pdfURL, barSelection: barSelection)
            .background(Color.white)
            .cornerRadius(DesignTokens.Radius.sm)
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .strokeBorder(DesignTokens.Colors.borderSubtle, lineWidth: 1)
            )
            .overlay(alignment: .topLeading) {
                if !highlightedBars.isEmpty {
                    Text(highlightedBars)
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .kerning(0.3)
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(.leading, 30)
                        .padding(.top, 25)
                }
            }
    }
}

#Preview {
    if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
        MusicSheetViewer(
            pdfURL: pdfURL,
            highlightedBars: "Bars 12–14",
            barSelection: .chopinBars12_14
        )
        .frame(height: 520)
        .padding()
        .background(DesignTokens.Colors.bgPrimary)
    } else {
        Text("PDF not found")
    }
}
