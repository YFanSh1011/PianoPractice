import SwiftUI
import PDFKit

/// Hi-fi run-through (§3.4). Dark chrome mirroring the drill screen, but
/// with a simpler sidebar (tempo + metronome toggle) and a large accent
/// "Finished run-through" CTA pinned to the bottom of the rail.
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
        ZStack {
            Color.ppDarkBg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                HStack(alignment: .top, spacing: 0) {
                    stage
                        .frame(maxWidth: .infinity)
                    sidebar
                        .frame(width: 300)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.dark)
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

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            Button { showEndSessionConfirm = true } label: {
                Label("End session", systemImage: "xmark")
                    .font(PPFont.ui(13, weight: .medium))
                    .foregroundStyle(Color.ppDarkText)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer()
            VStack(spacing: 2) {
                Text("Run-through")
                    .font(PPFont.display(16, weight: .medium))
                    .foregroundStyle(Color.ppDarkText)
                if let piece {
                    Text(piece.name)
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppDarkText2)
                }
            }
            Spacer()
            if state.audioRecorder.isRecording {
                Pill("REC", style: .rec)
            }
            if let session = state.currentSession {
                Pill(elapsedString(since: session.startedAt), style: .live)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color.ppDarkBg2)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.ppDarkLine),
                 alignment: .bottom)
    }

    private func elapsedString(since start: Date) -> String {
        let secs = Int(Date().timeIntervalSince(start))
        let m = secs / 60
        let s = secs % 60
        return String(format: "%d:%02d", m, s)
    }

    // MARK: - Stage

    private var stage: some View {
        Group {
            if let piece {
                SimplePDFReader(pdfFilename: piece.pdfFilename)
                    .background(Color.ppDarkBg)
            } else {
                Color.ppDarkBg
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            DarkSidebarCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Tempo")
                        .font(PPFont.caption)
                        .tracking(1.6)
                        .foregroundStyle(Color.ppDarkText2)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(tempo)")
                            .font(PPFont.mono(48, weight: .semibold))
                            .foregroundStyle(Color.ppDarkText)
                        Text("bpm")
                            .font(PPFont.ui(12))
                            .foregroundStyle(Color.ppDarkText2)
                    }
                    HStack(spacing: 8) {
                        darkStepper(system: "minus") {
                            tempo = max(40, tempo - 5)
                        }
                        Spacer()
                        darkStepper(system: "plus") {
                            tempo = min(240, tempo + 5)
                        }
                    }
                }
            }

            DarkSidebarCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Metronome")
                            .font(PPFont.bodyStrong)
                            .foregroundStyle(Color.ppDarkText)
                        Text(metronomeRunning ? "Running" : "Off")
                            .font(PPFont.small)
                            .foregroundStyle(Color.ppDarkText2)
                    }
                    Spacer()
                    Button {
                        if metronomeRunning {
                            metronome.stop()
                        } else {
                            metronome.start(bpm: tempo)
                        }
                        metronomeRunning.toggle()
                    } label: {
                        Image(systemName: metronomeRunning ? "metronome.fill" : "metronome")
                            .font(.title3)
                            .foregroundStyle(metronomeRunning ? Color.ppAccent : Color.ppDarkText)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.06))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()

            Button {
                showingEndPrompt = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark")
                    Text("Finished run-through")
                }
                .font(PPFont.ui(15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 54)
                .background(Color.ppAccent)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
        .background(Color.ppDarkBg2)
        .overlay(
            Rectangle()
                .frame(width: 1)
                .foregroundStyle(Color.ppDarkLine),
            alignment: .leading
        )
    }

    private func darkStepper(system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.ppDarkText)
                .frame(width: 30, height: 30)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Save

    private func save(result: AttemptResult, note: String) {
        state.setRunThroughResult(result)
        if !note.isEmpty, let sessionId = state.currentSessionId,
           let session = state.session(for: sessionId) {
            let merged = (session.note ?? "") + (session.note == nil ? "" : "\n\n") + note
            state.updateSessionNote(sessionId: sessionId, note: merged)
        }
        showingEndPrompt = false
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
        view.backgroundColor = UIColor(Color.ppDarkBg)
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
            ZStack {
                Color.ppPaper.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 18) {
                    Text("How did that go?").ppSectionLabel()
                    HStack(spacing: 10) {
                        resultButton("Solid", .solid, .ppClean)
                        resultButton("Mixed", .mixed, .ppMixed)
                        resultButton("Rough", .roughOverall, .ppRough)
                    }
                    Text("Notes (optional)").ppSectionLabel()
                    TextField("Anything worth remembering?", text: $notes, axis: .vertical)
                        .font(PPFont.body)
                        .lineLimit(3...6)
                        .ppFieldStyle()
                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle("Run-through result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    PPButton("Save", style: .primary, size: .sm) {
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
                .font(PPFont.ui(15, weight: .semibold))
                .foregroundStyle(selection == result ? .white : color)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(selection == result ? color : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(color.opacity(selection == result ? 1 : 0.5), lineWidth: 1.5)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Dark sidebar card helper (private duplicate of DrillScreen's
// DarkCard — each file owns its private styles to keep visibility scoped).

private struct DarkSidebarCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.white.opacity(0.04))
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous))
    }
}
