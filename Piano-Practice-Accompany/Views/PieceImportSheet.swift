import SwiftUI
import PDFKit

/// Side-by-side import sheet: the imported PDF on the left, a form on the
/// right for piece-level metadata. Name is required; everything else is
/// optional and can be filled in later via the piece-info editor.
struct PieceImportSheet: View {
    @Bindable var state: AppState
    let sourceURL: URL
    let onClose: () -> Void

    @State private var name: String
    @State private var composer: String = ""
    @State private var hasTargetTempo: Bool = false
    @State private var targetTempo: Int = 120
    @State private var beatsPerMeasure: Int = 4
    @State private var hasTotalBars: Bool = false
    @State private var totalBars: Int = 0

    @State private var isImporting = false
    @State private var importError: String?
    @State private var thumbnail: UIImage?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    init(state: AppState, sourceURL: URL, onClose: @escaping () -> Void) {
        self.state = state
        self.sourceURL = sourceURL
        self.onClose = onClose
        self._name = State(initialValue: PDFFileManager.shared.suggestedPieceName(from: sourceURL))
    }

    var body: some View {
        NavigationStack {
            layout
                .navigationTitle("Add piece")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            onClose()
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Open piece") {
                            Task { await performImport() }
                        }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || isImporting)
                    }
                }
                .task(loadThumbnail)
        }
        .presentationDetents([.large])
    }

    @ViewBuilder
    private var layout: some View {
        if horizontalSizeClass == .compact {
            // Phone / split view: stack vertically.
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    thumbnailView
                    formFields
                }
                .padding()
            }
        } else {
            // iPad: side-by-side.
            HStack(spacing: 0) {
                VStack {
                    Spacer()
                    thumbnailView
                        .frame(maxWidth: 340)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.secondarySystemBackground))

                Divider()

                ScrollView {
                    formFields
                        .padding(24)
                }
                .frame(maxWidth: 420)
            }
        }
    }

    private var thumbnailView: some View {
        Group {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(.separator)))
                    .shadow(radius: 4)
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(.tertiarySystemBackground))
                    .aspectRatio(3.0/4.0, contentMode: .fit)
                    .overlay(ProgressView())
            }
        }
        .padding()
    }

    private var formFields: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Piece")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("Name", text: $name)
                    .textFieldStyle(.roundedBorder)
                TextField("Composer (optional)", text: $composer)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Target tempo")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Toggle("Set a target tempo", isOn: $hasTargetTempo)
                if hasTargetTempo {
                    HStack {
                        Spacer()
                        TempoField(value: $targetTempo)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Time signature")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack {
                    Text("Beats per measure")
                    Spacer()
                    BeatsPerMeasurePicker(value: $beatsPerMeasure, includeUnset: false)
                }
                Text("Segments can override this per section.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Total bars (optional)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Toggle("I know the total bar count", isOn: $hasTotalBars)
                if hasTotalBars {
                    HStack {
                        Text("Bars")
                        Spacer()
                        BarNumberField(value: $totalBars)
                    }
                }
                Text("You can also fill these in later from the piece menu.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            if let importError {
                Text(importError)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func loadThumbnail() async {
        let url = sourceURL
        let needs = url.startAccessingSecurityScopedResource()
        defer { if needs { url.stopAccessingSecurityScopedResource() } }
        self.thumbnail = PDFDocumentThumbnailer.render(url: url)
    }

    private func performImport() async {
        isImporting = true
        defer { isImporting = false }
        do {
            let filename = try PDFFileManager.shared.importPDF(from: sourceURL)
            let trimmedComposer = composer.trimmingCharacters(in: .whitespaces)
            var piece = Piece(
                name: name.trimmingCharacters(in: .whitespaces),
                composer: trimmedComposer.isEmpty ? nil : trimmedComposer,
                pdfFilename: filename,
                targetTempo: hasTargetTempo ? targetTempo : nil,
                createdAt: Date()
            )
            piece.beatsPerMeasure = beatsPerMeasure
            if hasTotalBars, totalBars > 0 {
                piece.totalBars = totalBars
            }
            state.addPiece(piece)
            state.selectedPieceId = piece.id

            onClose()
            dismiss()

            Task.detached(priority: .utility) {
                if let tempo = await OCRService.detectTempo(in: filename) {
                    await MainActor.run {
                        if var existing = state.piece(for: piece.id) {
                            existing.detectedTempo = tempo.bpm
                            state.updatePiece(existing)
                        }
                    }
                }
                let bars = await OCRService.detectBarNumbers(in: filename)
                await MainActor.run {
                    if var existing = state.piece(for: piece.id) {
                        existing.barNumberMap = bars
                        state.updatePiece(existing)
                    }
                }
            }
        } catch {
            importError = "Couldn't import that PDF. Try a different file."
        }
    }
}

// MARK: - Minimal thumbnail renderer from an arbitrary PDF URL

private enum PDFDocumentThumbnailer {
    static func render(url: URL) -> UIImage? {
        guard let doc = PDFDocument(url: url), let page = doc.page(at: 0) else { return nil }
        return page.thumbnail(of: CGSize(width: 480, height: 640), for: .mediaBox)
    }
}
