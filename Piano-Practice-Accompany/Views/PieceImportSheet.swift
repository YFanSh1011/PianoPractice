import SwiftUI
import PDFKit

struct PieceImportSheet: View {
    @Bindable var state: AppState
    let sourceURL: URL
    let onClose: () -> Void

    @State private var name: String
    @State private var composer: String = ""
    @State private var isImporting = false
    @State private var importError: String?
    @State private var thumbnail: UIImage?

    @Environment(\.dismiss) private var dismiss

    init(state: AppState, sourceURL: URL, onClose: @escaping () -> Void) {
        self.state = state
        self.sourceURL = sourceURL
        self.onClose = onClose
        self._name = State(initialValue: PDFFileManager.shared.suggestedPieceName(from: sourceURL))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        if let thumbnail {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 180)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(.separator)))
                        } else {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(.secondarySystemBackground))
                                .frame(width: 140, height: 180)
                        }
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Piece") {
                    TextField("Name", text: $name)
                    TextField("Composer (optional)", text: $composer)
                }

                if let importError {
                    Section {
                        Text(importError).foregroundStyle(.red)
                    }
                }
            }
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
            .task {
                let url = sourceURL
                let needs = url.startAccessingSecurityScopedResource()
                defer { if needs { url.stopAccessingSecurityScopedResource() } }
                self.thumbnail = PDFDocumentThumbnailer.render(url: url)
            }
        }
    }

    private func performImport() async {
        isImporting = true
        defer { isImporting = false }
        do {
            let filename = try PDFFileManager.shared.importPDF(from: sourceURL)
            let trimmedComposer = composer.trimmingCharacters(in: .whitespaces)
            let piece = Piece(
                name: name.trimmingCharacters(in: .whitespaces),
                composer: trimmedComposer.isEmpty ? nil : trimmedComposer,
                pdfFilename: filename,
                targetTempo: nil,
                createdAt: Date()
            )
            state.addPiece(piece)
            state.selectedPieceId = piece.id

            // Close the sheet
            onClose()
            dismiss()

            // Run OCR in background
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
        return page.thumbnail(of: CGSize(width: 400, height: 520), for: .mediaBox)
    }
}
