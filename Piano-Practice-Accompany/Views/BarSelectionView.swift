import SwiftUI
import PDFKit

/// Screen for selecting bars on the PDF before practice
struct BarSelectionView: View {
    let pdfURL: URL
    let pieceTitle: String
    @Binding var selection: BarSelection?
    var onConfirm: (_ shouldSave: Bool, _ name: String?) -> Void
    var onCancel: () -> Void

    @State private var currentPage: Int = 1
    @State private var totalPages: Int = 1
    @State private var showingSavePrompt = false
    @State private var startBarText = ""
    @State private var endBarText = ""

    // Auto-detect state
    @State private var useAutoDetect: Bool = true
    @State private var isDetecting: Bool = false
    @State private var detectedBars: [DetectedBar]? = nil
    @State private var detectionResult: BarDetectionResult? = nil
    @State private var detectionError: String? = nil
    @State private var selectedBarRange: ClosedRange<Int>? = nil

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: onCancel) {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16))
                        Text("Back")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                    }
                    .foregroundColor(DesignTokens.Colors.textSecondary)
                }

                Spacer()

                Text("Select Practice Bars")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                Spacer()

                Button(action: {
                    showingSavePrompt = true
                }) {
                    Text("Done")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.accentPrimary)
                }
                .disabled(selection == nil)
                .opacity(selection == nil ? 0.4 : 1.0)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 20)
            .background(DesignTokens.Colors.bgPrimary)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DesignTokens.Colors.borderSubtle)
                    .frame(height: 1)
            }

            // Mode toggle + instructions
            VStack(spacing: 8) {
                // Mode toggle
                HStack(spacing: 16) {
                    Picker("Mode", selection: $useAutoDetect) {
                        Text("Auto-detect").tag(true)
                        Text("Manual select").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 280)

                    Spacer()

                    // Status info
                    if useAutoDetect {
                        if isDetecting {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .scaleEffect(0.8)
                                Text("Analyzing bars...")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                    .foregroundColor(DesignTokens.Colors.textMuted)
                            }
                        } else if let result = detectionResult {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(DesignTokens.Colors.accentPrimary)
                                    .font(.system(size: 14))
                                Text("\(result.totalBars) bars detected")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                    .foregroundColor(DesignTokens.Colors.textSecondary)
                            }
                        } else if let error = detectionError {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                    .font(.system(size: 14))
                                Text(error)
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                    .foregroundColor(DesignTokens.Colors.textMuted)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                // Instructions
                if useAutoDetect {
                    if detectedBars != nil && !isDetecting {
                        Text("Tap a bar to start selection, then tap another to set the range")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                    }
                } else {
                    Text("Drag to select the bars you want to practice")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }

                if selection != nil {
                    HStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(DesignTokens.Colors.accentPrimary)

                        if let range = selectedBarRange, useAutoDetect {
                            Text("Bars \(range.lowerBound)–\(range.upperBound) selected • Tap 'Done' to continue")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.textMuted)
                        } else {
                            Text("Selection saved • Tap 'Done' to continue")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.textMuted)
                        }
                    }
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(DesignTokens.Colors.bgSurface)

            // PDF view area
            ZStack {
                if useAutoDetect, let bars = detectedBars, !bars.isEmpty {
                    // Auto-detect mode: show PDF with detected bar overlay
                    AutoDetectPDFView(
                        pdfURL: pdfURL,
                        detectedBars: bars,
                        selectedRange: $selectedBarRange,
                        selection: $selection,
                        currentPage: $currentPage,
                        totalPages: $totalPages
                    )
                    .padding(40)
                } else {
                    // Manual mode (or detection not complete): show interactive drag selector
                    PDFSelectorWithNavigation(
                        pdfURL: pdfURL,
                        selection: $selection,
                        currentPage: $currentPage,
                        totalPages: $totalPages
                    )
                    .padding(40)
                }
            }
            .background(DesignTokens.Colors.bgSurface)

            // Quick actions
            HStack(spacing: 16) {
                if selection != nil {
                    Button(action: {
                        selection = nil
                        selectedBarRange = nil
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                            Text("Clear Selection")
                        }
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(DesignTokens.Colors.bgSurface)
                        .cornerRadius(DesignTokens.Radius.md)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                    }
                }
            }
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .background(DesignTokens.Colors.bgPrimary)
        }
        .background(DesignTokens.Colors.bgPrimary)
        .onChange(of: useAutoDetect) { _, newValue in
            if newValue {
                // Switching to auto-detect — clear manual selection and run detection
                selection = nil
                selectedBarRange = nil
                if detectedBars == nil {
                    runDetection()
                }
            } else {
                // Switching to manual — clear auto selection
                selection = nil
                selectedBarRange = nil
            }
        }
        .onAppear {
            if useAutoDetect {
                runDetection()
            }
        }
        .sheet(isPresented: $showingSavePrompt) {
            SaveSelectionPrompt(
                startBarText: $startBarText,
                endBarText: $endBarText,
                onSave: {
                    let start = startBarText.trimmingCharacters(in: .whitespaces)
                    let end = endBarText.trimmingCharacters(in: .whitespaces)
                    let name: String?
                    if !start.isEmpty && !end.isEmpty {
                        name = "Bars \(start)–\(end)"
                    } else if !start.isEmpty {
                        name = "Bar \(start)"
                    } else {
                        name = nil
                    }
                    // Store bar numbers into the selection
                    if let s = Int(start), let e = Int(end) {
                        selection?.startBar = s
                        selection?.endBar = e
                    }
                    onConfirm(true, name)
                },
                onSkip: {
                    onConfirm(false, nil)
                }
            )
            .presentationDetents([.height(360)])
        }
        .onChange(of: showingSavePrompt) { _, showing in
            if showing {
                // Pre-fill from auto-detected range or selection
                if let range = selectedBarRange {
                    startBarText = "\(range.lowerBound)"
                    endBarText = "\(range.upperBound)"
                } else if let sel = selection {
                    startBarText = sel.startBar.map { "\($0)" } ?? ""
                    endBarText = sel.endBar.map { "\($0)" } ?? ""
                } else {
                    startBarText = ""
                    endBarText = ""
                }
            }
        }
    }

    private func runDetection() {
        guard !isDetecting else { return }
        isDetecting = true
        detectionError = nil

        guard let pdfDocument = PDFDocument(url: pdfURL) else {
            isDetecting = false
            detectionError = "Could not load PDF"
            return
        }

        Task {
            let result = await BarDetector.detect(pdfDocument: pdfDocument)

            await MainActor.run {
                isDetecting = false
                detectionResult = result

                if result.bars.isEmpty {
                    detectionError = result.warnings.first ?? "No bars detected"
                    detectedBars = nil
                    // Auto-switch to manual mode
                    useAutoDetect = false
                } else {
                    detectedBars = result.bars
                }
            }
        }
    }
}

// MARK: - Auto-Detect PDF View

/// PDF viewer with detected bar overlay for tap selection
struct AutoDetectPDFView: View {
    let pdfURL: URL
    let detectedBars: [DetectedBar]
    @Binding var selectedRange: ClosedRange<Int>?
    @Binding var selection: BarSelection?
    @Binding var currentPage: Int
    @Binding var totalPages: Int

    @State private var pdfDocument: PDFDocument?

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // PDF rendered as image (non-interactive, just display)
                if let pdfDocument = pdfDocument,
                   let page = pdfDocument.page(at: currentPage - 1) {
                    PDFPageImageView(page: page)

                    // Overlay with detected bars for current page
                    let pageBars = detectedBars.filter { $0.pageIndex == currentPage - 1 }
                    if !pageBars.isEmpty {
                        DetectedBarOverlay(
                            detectedBars: pageBars,
                            pdfPage: page,
                            viewSize: geometry.size,
                            selectedRange: $selectedRange,
                            onSelectionChanged: { newSelection in
                                selection = newSelection
                            }
                        )
                    }
                }

                // Page navigation arrows
                HStack {
                    if currentPage > 1 {
                        Button(action: {
                            currentPage -= 1
                        }) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 32, weight: .light))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                                .frame(width: 64, height: 120)
                                .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                                .cornerRadius(DesignTokens.Radius.md)
                                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 20)
                    }

                    Spacer()

                    if currentPage < totalPages {
                        Button(action: {
                            currentPage += 1
                        }) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 32, weight: .light))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                                .frame(width: 64, height: 120)
                                .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                                .cornerRadius(DesignTokens.Radius.md)
                                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 20)
                    }
                }

                // Page indicator
                VStack {
                    Spacer()
                    if totalPages > 1 {
                        Text("Page \(currentPage) of \(totalPages)")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                            .cornerRadius(DesignTokens.Radius.sm)
                            .padding(.bottom, 20)
                    }
                }
            }
        }
        .onAppear {
            pdfDocument = PDFDocument(url: pdfURL)
            totalPages = pdfDocument?.pageCount ?? 1
        }
    }
}

/// Renders a single PDF page as an image
struct PDFPageImageView: View {
    let page: PDFPage

    var body: some View {
        GeometryReader { geometry in
            let pageBounds = page.bounds(for: .mediaBox)
            let image = page.thumbnail(of: fitSize(pageBounds.size, into: geometry.size), for: .mediaBox)

            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
        }
    }

    private func fitSize(_ pageSize: CGSize, into viewSize: CGSize) -> CGSize {
        let scaleX = viewSize.width / pageSize.width
        let scaleY = viewSize.height / pageSize.height
        let scale = min(scaleX, scaleY)
        return CGSize(width: pageSize.width * scale, height: pageSize.height * scale)
    }
}

/// Prompt asking user if they want to save the selection
struct SaveSelectionPrompt: View {
    @Binding var startBarText: String
    @Binding var endBarText: String
    @Environment(\.dismiss) var dismiss

    var onSave: () -> Void
    var onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Text("Save this selection?")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                Text("Save it to quickly access later, or just practice once.")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .foregroundColor(DesignTokens.Colors.textMuted)
                    .multilineTextAlignment(.center)
            }

            // Bars input — two fields
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start Bar")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    TextField("e.g., 12", text: $startBarText)
                        .keyboardType(.numberPad)
                        .font(.custom(DesignTokens.Typography.fontMono, size: 15))
                        .padding(12)
                        .background(DesignTokens.Colors.bgSurface)
                        .cornerRadius(DesignTokens.Radius.sm)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("End Bar")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    TextField("e.g., 14", text: $endBarText)
                        .keyboardType(.numberPad)
                        .font(.custom(DesignTokens.Typography.fontMono, size: 15))
                        .padding(12)
                        .background(DesignTokens.Colors.bgSurface)
                        .cornerRadius(DesignTokens.Radius.sm)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                }
            }

            // Actions
            VStack(spacing: 12) {
                Button(action: {
                    dismiss()
                    onSave()
                }) {
                    Text("Save & Continue")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)

                Button(action: {
                    dismiss()
                    onSkip()
                }) {
                    Text("Just Practice Once")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(32)
        .background(DesignTokens.Colors.bgPrimary)
    }
}

/// Wrapper that adds page navigation to the PDF selector
struct PDFSelectorWithNavigation: View {
    let pdfURL: URL
    @Binding var selection: BarSelection?
    @Binding var currentPage: Int
    @Binding var totalPages: Int

    @State private var pdfView: InteractivePDFView?

    var body: some View {
        ZStack {
            InteractivePDFSelectorWrapper(
                pdfURL: pdfURL,
                selection: $selection,
                currentPage: $currentPage,
                totalPages: $totalPages,
                pdfView: $pdfView
            )

            // Page navigation arrows
            HStack {
                // Previous page button
                if currentPage > 1 {
                    Button(action: {
                        pdfView?.goToPreviousPage()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .frame(width: 64, height: 120)
                            .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                            .cornerRadius(DesignTokens.Radius.md)
                            .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 20)
                }

                Spacer()

                // Next page button
                if currentPage < totalPages {
                    Button(action: {
                        pdfView?.goToNextPage()
                    }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .frame(width: 64, height: 120)
                            .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                            .cornerRadius(DesignTokens.Radius.md)
                            .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                }
            }

            // Page indicator at bottom
            VStack {
                Spacer()
                if totalPages > 1 {
                    Text("Page \(currentPage) of \(totalPages)")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                        .cornerRadius(DesignTokens.Radius.sm)
                        .padding(.bottom, 20)
                }
            }
        }
    }
}

/// UIViewRepresentable wrapper to capture PDF view reference
struct InteractivePDFSelectorWrapper: UIViewRepresentable {
    let pdfURL: URL
    @Binding var selection: BarSelection?
    @Binding var currentPage: Int
    @Binding var totalPages: Int
    @Binding var pdfView: InteractivePDFView?

    func makeUIView(context: Context) -> InteractivePDFView {
        let pdfView = InteractivePDFView(pdfURL: pdfURL)
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .horizontal
        pdfView.backgroundColor = .white
        pdfView.isSelectionMode = true

        // Enable zoom and user interaction
        pdfView.isUserInteractionEnabled = true
        pdfView.minScaleFactor = pdfView.scaleFactorForSizeToFit
        pdfView.maxScaleFactor = 4.0

        pdfView.setBarSelection(selection)
        pdfView.onSelectionChanged = { newSelection in
            selection = newSelection
        }

        DispatchQueue.main.async {
            self.pdfView = pdfView
        }

        return pdfView
    }

    func updateUIView(_ pdfView: InteractivePDFView, context: Context) {
        if context.coordinator.previousSelection != selection {
            pdfView.setBarSelection(selection)
            context.coordinator.previousSelection = selection
        }

        // Update page info
        DispatchQueue.main.async {
            currentPage = pdfView.currentPageNumber
            totalPages = pdfView.totalPages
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
        BarSelectionView(
            pdfURL: pdfURL,
            pieceTitle: "Chopin — Nocturne Op.9 No.2",
            selection: .constant(.chopinBars12_14),
            onConfirm: { shouldSave, name in
                print("Confirmed - Save: \(shouldSave), Name: \(name ?? "none")")
            },
            onCancel: { print("Cancelled") }
        )
        .frame(width: 1024, height: 768)
    }
}
