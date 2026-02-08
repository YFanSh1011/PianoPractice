import SwiftUI
import PDFKit

/// Library screen showing all music pieces
struct LibraryView: View {
    @ObservedObject var dataManager: DataManager
    @State private var selectedPiece: MusicPiece?
    @State private var showingAddPiece = false
    var onClose: () -> Void = {}
    var onOpen: (MusicPiece) -> Void = { _ in }
    var onSetFocus: (MusicPiece) -> Void = { _ in }
    var onViewProgress: (MusicPiece) -> Void = { _ in }
    var onEditSetup: (MusicPiece) -> Void = { _ in }

    init(dataManager: DataManager, onClose: @escaping () -> Void = {}, onOpen: @escaping (MusicPiece) -> Void = { _ in }, onSetFocus: @escaping (MusicPiece) -> Void = { _ in }, onViewProgress: @escaping (MusicPiece) -> Void = { _ in }, onEditSetup: @escaping (MusicPiece) -> Void = { _ in }) {
        self.dataManager = dataManager
        self.onClose = onClose
        self.onOpen = onOpen
        self.onSetFocus = onSetFocus
        self.onViewProgress = onViewProgress
        self.onEditSetup = onEditSetup
        _selectedPiece = State(initialValue: dataManager.pieces.first)
    }

    private var focusPiece: MusicPiece? {
        dataManager.pieces.first(where: { $0.isFocus })
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header with close button
            HStack(spacing: 0) {
                Text("Library")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .kerning(0.5)
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                Spacer()

                // Add piece button
                Button(action: { showingAddPiece = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 18))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text("Add Piece")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)

                // Close button (visible when navigated to from another screen)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(8)
                }
                .buttonStyle(.plain)
            }
            .frame(height: 64)
            .padding(.horizontal, 48)

            // Focus piece banner
            if let focus = focusPiece {
                Button(action: { onOpen(focus) }) {
                    HStack(spacing: 20) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(focus.fullTitle)
                                .font(.custom(DesignTokens.Typography.fontPrimary, size: 18))
                                .fontWeight(.medium)
                                .foregroundColor(DesignTokens.Colors.textPrimary)

                            Text(focus.metadata)
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.textMuted)
                        }

                        Spacer()

                        Text("Continue Practice")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .fontWeight(.medium)
                            .foregroundColor(DesignTokens.Colors.textInverted)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(DesignTokens.Colors.accentPrimary)
                            .cornerRadius(DesignTokens.Radius.md)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .background(DesignTokens.Colors.bgPrimary)
                    .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 48)
                .padding(.bottom, 16)
            }

            if dataManager.pieces.isEmpty {
                // Empty state
                Spacer()
                VStack(spacing: 20) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 48))
                        .foregroundColor(DesignTokens.Colors.textMuted)

                    Text("No pieces yet")
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 22))
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    Text("Add your first piece to start practicing")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textMuted)

                    Button(action: { showingAddPiece = true }) {
                        Text("Add Your First Piece")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .fontWeight(.medium)
                            .foregroundColor(DesignTokens.Colors.textInverted)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 14)
                            .background(DesignTokens.Colors.accentPrimary)
                            .cornerRadius(DesignTokens.Radius.md)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
                Spacer()
            } else {
                // Main content
                HStack(spacing: 48) {
                    // Piece list
                    VStack(spacing: 2) {
                        ForEach(dataManager.pieces) { piece in
                            LibraryItemView(
                                piece: piece,
                                isSelected: selectedPiece?.id == piece.id
                            ) {
                                selectedPiece = piece
                            }
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Action panel
                    VStack(spacing: 24) {
                        if let selected = selectedPiece {
                            Text(selected.fullTitle)
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .lineSpacing(1.4 * 15 - 15)
                                .multilineTextAlignment(.center)
                                .foregroundColor(DesignTokens.Colors.textSecondary)

                            // Open button
                            Button(action: { onOpen(selected) }) {
                                Text("Open")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                    .fontWeight(.medium)
                                    .foregroundColor(DesignTokens.Colors.textInverted)
                                    .frame(width: 180, height: 44)
                                    .background(DesignTokens.Colors.accentPrimary)
                                    .cornerRadius(DesignTokens.Radius.md)
                            }
                            .buttonStyle(.plain)

                            // Set as Focus button
                            Button(action: { onSetFocus(selected) }) {
                                Text("Set as Focus")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                    .foregroundColor(DesignTokens.Colors.textSecondary)
                                    .frame(width: 180, height: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)

                            // View Progress button
                            Button(action: { onViewProgress(selected) }) {
                                Text("View Progress")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                    .foregroundColor(DesignTokens.Colors.textSecondary)
                                    .frame(width: 180, height: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)

                            // Edit Setup button
                            Button(action: { onEditSetup(selected) }) {
                                Text("Edit Setup")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                    .foregroundColor(DesignTokens.Colors.textSecondary)
                                    .frame(width: 180, height: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .frame(width: 280)
                }
                .padding(.horizontal, 48)
                .padding(.bottom, 48)
            }
        }
        .background(DesignTokens.Colors.bgSurface)
        .fullScreenCover(isPresented: $showingAddPiece) {
            AddPieceSheet(dataManager: dataManager) { newPiece in
                selectedPiece = newPiece
            }
        }
    }
}

// MARK: - Add Piece Sheet (PDF-First Flow)

struct AddPieceSheet: View {
    @ObservedObject var dataManager: DataManager
    var onAdded: (MusicPiece) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss

    // PDF state
    @State private var showingFilePicker = false
    @State private var pdfFileName: String?
    @State private var pdfDocument: PDFDocument?

    // Form fields
    @State private var composer = ""
    @State private var title = ""
    @State private var key = ""
    @State private var totalBarsText = ""
    @State private var targetBPMText = ""

    // Bar detection
    @State private var isDetectingBars = false
    @State private var detectedBarCount: Int?

    private var canSave: Bool {
        pdfFileName != nil &&
        !composer.trimmingCharacters(in: .whitespaces).isEmpty &&
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            HStack {
                Button("Cancel") { dismiss() }
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                    .foregroundColor(DesignTokens.Colors.textMuted)

                Spacer()

                Text("Add Piece")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .kerning(0.5)
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                Spacer()

                Button("Add") {
                    let piece = MusicPiece(
                        composer: composer.trimmingCharacters(in: .whitespaces),
                        title: title.trimmingCharacters(in: .whitespaces),
                        key: key.trimmingCharacters(in: .whitespaces),
                        lastPracticed: Date(),
                        totalBars: Int(totalBarsText),
                        targetBPM: Int(targetBPMText),
                        pdfFileName: pdfFileName
                    )
                    dataManager.addPiece(piece)
                    onAdded(piece)
                    dismiss()
                }
                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                .fontWeight(.medium)
                .foregroundColor(canSave ? DesignTokens.Colors.accentPrimary : DesignTokens.Colors.textMuted)
                .disabled(!canSave)
            }
            .padding(.horizontal, 32)
            .frame(height: 56)

            Divider()
                .background(DesignTokens.Colors.borderSubtle)

            if pdfDocument != nil {
                // Phase 2: Split view — PDF preview + form
                HStack(spacing: 0) {
                    // Left: PDF preview
                    SimplePDFView(document: pdfDocument!)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(white: 0.95))

                    Divider()
                        .background(DesignTokens.Colors.borderSubtle)

                    // Right: Form
                    ScrollView {
                        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                            // PDF filename indicator
                            HStack(spacing: 8) {
                                Image(systemName: "doc.fill")
                                    .foregroundColor(DesignTokens.Colors.accentPrimary)
                                Text(pdfFileName ?? "")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                    .foregroundColor(DesignTokens.Colors.textMuted)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                Spacer()

                                Button("Change") {
                                    showingFilePicker = true
                                }
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.accentPrimary)
                            }
                            .padding(12)
                            .background(DesignTokens.Colors.bgPrimary)
                            .cornerRadius(DesignTokens.Radius.sm)

                            // Piece details
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                                Text("Piece Details")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                    .kerning(0.2)
                                    .foregroundColor(DesignTokens.Colors.textSecondary)

                                formField(label: "Composer", text: $composer, placeholder: "e.g. Chopin")
                                formField(label: "Title", text: $title, placeholder: "e.g. Nocturne Op. 9 No. 2")
                                formField(label: "Key", text: $key, placeholder: "e.g. E-flat major")
                            }

                            // Practice setup
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                                Text("Practice Setup")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                    .kerning(0.2)
                                    .foregroundColor(DesignTokens.Colors.textSecondary)

                                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                                    HStack(spacing: 8) {
                                        Text("Total bars")
                                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                            .foregroundColor(DesignTokens.Colors.textMuted)

                                        if isDetectingBars {
                                            ProgressView()
                                                .scaleEffect(0.7)
                                        } else if detectedBarCount != nil {
                                            Text("(auto-detected)")
                                                .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                                                .foregroundColor(DesignTokens.Colors.textMuted)
                                        }
                                    }

                                    TextField("64", text: $totalBarsText)
                                        .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                                        .foregroundColor(DesignTokens.Colors.textPrimary)
                                        .padding(.horizontal, 16)
                                        .frame(height: 44)
                                        .background(Color.clear)
                                        .cornerRadius(DesignTokens.Radius.sm)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                        )
                                        .keyboardType(.numberPad)
                                }

                                formField(label: "Target BPM", text: $targetBPMText, placeholder: "132", isNumeric: true)
                            }
                        }
                        .padding(32)
                    }
                    .frame(width: 380)
                }
            } else {
                // Phase 1: Placeholder — prompt to select PDF
                VStack(spacing: 24) {
                    Spacer()

                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 56))
                        .foregroundColor(DesignTokens.Colors.textMuted)

                    Text("Select a PDF to get started")
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 22))
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    Text("The app will analyze the sheet music and pre-fill piece details from the filename.")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 400)

                    Button(action: { showingFilePicker = true }) {
                        HStack(spacing: 8) {
                            Image(systemName: "folder")
                            Text("Browse Files")
                        }
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
            }
        }
        .background(DesignTokens.Colors.bgSurface)
        .onAppear {
            // Delay to allow fullScreenCover animation to complete,
            // otherwise the file picker silently fails to present.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                showingFilePicker = true
            }
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            handleFileSelection(result)
        }
    }

    @ViewBuilder
    private func formField(label: String, text: Binding<String>, placeholder: String, isNumeric: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text(label)
                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                .foregroundColor(DesignTokens.Colors.textMuted)

            TextField(placeholder, text: text)
                .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                .foregroundColor(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .background(Color.clear)
                .cornerRadius(DesignTokens.Radius.sm)
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                )
                .keyboardType(isNumeric ? .numberPad : .default)
        }
    }

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }

        do {
            let storedName = try PDFFileManager.copyPDF(from: url)
            pdfFileName = storedName

            // Parse filename for hints
            let hints = PDFFileManager.parseFilename(storedName)
            if composer.isEmpty { composer = hints.composer }
            if title.isEmpty { title = hints.title }

            // Load the PDF for preview
            if let resolvedURL = PDFFileManager.resolveURL(for: storedName) {
                pdfDocument = PDFDocument(url: resolvedURL)

                // Run bar detection with a separate PDFDocument instance
                // (PDFDocument is not thread-safe)
                isDetectingBars = true
                Task {
                    guard let detectionDoc = PDFDocument(url: resolvedURL) else { return }
                    let detection = await BarDetector.detect(pdfDocument: detectionDoc)
                    await MainActor.run {
                        isDetectingBars = false
                        if detection.totalBars > 0 {
                            detectedBarCount = detection.totalBars
                            totalBarsText = "\(detection.totalBars)"
                        }
                    }
                }
            }
        } catch {
            print("Failed to copy PDF: \(error)")
        }
    }
}

// MARK: - Simple PDF View (UIViewRepresentable)

struct SimplePDFView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFKit.PDFView {
        let view = PDFKit.PDFView()
        view.document = document
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        return view
    }

    func updateUIView(_ uiView: PDFKit.PDFView, context: Context) {
        if uiView.document !== document {
            uiView.document = document
        }
    }
}

#Preview {
    LibraryView(
        dataManager: DataManager.shared,
        onClose: {
            print("Close tapped")
        },
        onOpen: { piece in
            print("Open: \(piece.fullTitle)")
        },
        onSetFocus: { piece in
            print("Set focus: \(piece.fullTitle)")
        }
    )
    .frame(width: 1024, height: 768)
}
