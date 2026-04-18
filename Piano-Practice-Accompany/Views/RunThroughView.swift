import SwiftUI
import PDFKit

/// Full-screen mode for playing the piece from top to bottom with a simple
/// solid/mixed/rough post-play assessment. Tied to a runThrough module.
struct RunThroughView: View {
    @Bindable var state: AppState

    @State private var tempo: Int = 85
    @State private var showingEndPrompt = false
    @State private var showEndSessionConfirm = false
    @State private var metronome = MetronomeService()
    @State private var metronomeRunning = false

    private var piece: Piece? {
        guard let session = state.currentSession else { return nil }
        return state.piece(for: session.pieceId)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            if let piece {
                SimplePDFReader(pdfFilename: piece.pdfFilename)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Spacer()
            }
            bottomBar
        }
        .background(Color(.systemBackground))
        .onAppear {
            if let p = piece, let t = p.targetTempo ?? p.detectedTempo {
                tempo = t
            }
        }
        .onDisappear {
            metronome.stop()
            metronomeRunning = false
        }
        .onChange(of: tempo) { _, newValue in
            if metronomeRunning {
                metronome.updateTempo(newValue)
            }
        }
        .sheet(isPresented: $showingEndPrompt) {
            RunThroughResultSheet { result, note in
                save(result: result, note: note)
            }
            .presentationDetents([.medium])
        }
        .confirmationDialog("End the session?",
                            isPresented: $showEndSessionConfirm,
                            titleVisibility: .visible) {
            Button("End session", role: .destructive) {
                let id = state.endSession()
                state.activeCover = id.map { .summary(sessionId: $0) }
            }
            Button("Continue", role: .cancel) {}
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                showEndSessionConfirm = true
            } label: {
                Label("End session", systemImage: "xmark")
            }
            .buttonStyle(.bordered)
            Spacer()
            Text("Run-through")
                .font(.headline)
            Spacer()
            HStack(spacing: 4) {
                Button { tempo = max(40, tempo - 5) } label: { Image(systemName: "minus.circle.fill") }
                Text("\(tempo) BPM")
                    .font(.body.monospacedDigit())
                    .frame(minWidth: 72)
                Button { tempo = min(240, tempo + 5) } label: { Image(systemName: "plus.circle.fill") }
                Button {
                    if metronomeRunning {
                        metronome.stop()
                        metronomeRunning = false
                    } else {
                        metronome.start(bpm: tempo)
                        metronomeRunning = true
                    }
                } label: {
                    Image(systemName: metronomeRunning ? "metronome.fill" : "metronome")
                }
                .padding(.leading, 6)
            }
            .font(.title3)
        }
        .padding()
    }

    private var bottomBar: some View {
        HStack {
            Spacer()
            Button {
                showingEndPrompt = true
            } label: {
                Label("Finished run-through", systemImage: "checkmark")
                    .font(.title3.bold())
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemBackground))
    }

    private func save(result: AttemptResult, note: String) {
        state.setRunThroughResult(result)
        if !note.isEmpty, let sessionId = state.currentSessionId, let session = state.session(for: sessionId) {
            let merged = (session.note ?? "") + (session.note == nil ? "" : "\n\n") + note
            state.updateSessionNote(sessionId: sessionId, note: merged)
        }
        showingEndPrompt = false
        // Bring the user back to piece detail; session still active.
        state.activeCover = nil
    }
}

/// PDF reader with no segmentation overlay — plain, full PDF for run-through.
private struct SimplePDFReader: UIViewRepresentable {
    let pdfFilename: String

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .secondarySystemBackground
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        let url = PDFFileManager.shared.url(for: pdfFilename)
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }
}

struct RunThroughResultSheet: View {
    let onSave: (AttemptResult, String) -> Void
    @State private var selection: AttemptResult?
    @State private var notes: String = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("How did that go?") {
                    HStack(spacing: 10) {
                        resultButton("Solid", .solid, .green)
                        resultButton("Mixed", .mixed, .yellow)
                        resultButton("Rough", .roughOverall, .orange)
                    }
                    .padding(.vertical, 4)
                }
                Section("Notes (optional)") {
                    TextField("Anything worth remembering?", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Run-through result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let sel = selection {
                            onSave(sel, notes)
                            dismiss()
                        }
                    }
                    .disabled(selection == nil)
                }
            }
        }
    }

    private func resultButton(_ title: String, _ result: AttemptResult, _ color: Color) -> some View {
        Button {
            selection = result
        } label: {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(selection == result ? color : .gray)
    }
}
