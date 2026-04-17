import SwiftUI
import PDFKit

struct DrillScreen: View {
    let state: AppState
    let segment: Segment
    let piece: Piece
    let drill: DrillState
    let onFinished: (Attempt) -> Void
    let onAbort: () -> Void

    @State private var localMode: DrillMode
    @State private var tempo: Int
    @State private var repResults: [AttemptResult] = []
    @State private var startedAt: Date = Date()
    @State private var currentRegionIndex: Int = 0
    @State private var completionPrompt: CompletionPrompt?
    @State private var flashCounter = false

    @State private var timerActive = false
    @State private var timerRemaining: Int
    @State private var timer: Timer?
    @State private var timeModeCompleted = false

    @State private var metronome = MetronomeService()
    @State private var beatPulse = false
    @State private var beatTask: Task<Void, Never>?

    init(state: AppState,
         segment: Segment,
         piece: Piece,
         drill: DrillState,
         onFinished: @escaping (Attempt) -> Void,
         onAbort: @escaping () -> Void) {
        self.state = state
        self.segment = segment
        self.piece = piece
        self.drill = drill
        self.onFinished = onFinished
        self.onAbort = onAbort
        self._localMode = State(initialValue: drill.mode)
        self._tempo = State(initialValue: drill.tempo)
        self._timerRemaining = State(initialValue: segment.timeModeDurationSeconds)
    }

    private struct CompletionPrompt: Identifiable {
        let id = UUID()
        let suggestedNext: Int
    }

    private var totalReps: Int { segment.repModeTargetReps }
    private var consecutiveClean: Int {
        var running = 0
        for r in repResults.reversed() {
            if r == .clean { running += 1 } else { break }
        }
        return running
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            pdfArea
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            bottomBar
        }
        .background(Color(.systemBackground))
        .onAppear {
            startedAt = Date()
            metronome.start(bpm: tempo)
            startBeatPulse()
        }
        .onDisappear {
            metronome.stop()
            timer?.invalidate()
            beatTask?.cancel()
            beatTask = nil
        }
        .onChange(of: tempo) { _, newValue in
            metronome.updateTempo(newValue)
        }
        .sheet(item: $completionPrompt) { prompt in
            RepCompletionPrompt(
                currentTempo: tempo,
                suggestedNext: prompt.suggestedNext,
                finalTarget: RecommendationEngine.pieceFinalTempo(for: segment, piece: piece),
                onChoice: { choice in
                    completionPrompt = nil
                    save(with: choice)
                }
            )
            .presentationDetents([.fraction(0.35)])
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Button {
                onAbort()
            } label: {
                Label("End session", systemImage: "xmark")
            }
            .buttonStyle(.bordered)
            Spacer()
            Menu {
                Picker("Mode", selection: $localMode) {
                    ForEach(DrillMode.allCases) { m in
                        Text(m.label).tag(m)
                    }
                }
            } label: {
                Label("Mode: \(localMode.label)", systemImage: "slider.horizontal.3")
            }
            .disabled(hasStarted)
        }
        .padding()
    }

    // MARK: - PDF area

    private var pdfArea: some View {
        ZStack {
            if segment.bounds.indices.contains(currentRegionIndex) {
                let bounds = segment.bounds[currentRegionIndex]
                FocusedPDFView(pdfFilename: piece.pdfFilename,
                               pageIndex: bounds.pageIndex,
                               focusRect: bounds.rect)
            }
            if segment.bounds.count > 1 {
                HStack {
                    Button {
                        currentRegionIndex = max(0, currentRegionIndex - 1)
                    } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.ultraThickMaterial)
                    }
                    .disabled(currentRegionIndex == 0)
                    Spacer()
                    Text("Region \(currentRegionIndex + 1) of \(segment.bounds.count)")
                        .font(.caption.monospaced())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                    Spacer()
                    Button {
                        currentRegionIndex = min(segment.bounds.count - 1, currentRegionIndex + 1)
                    } label: {
                        Image(systemName: "chevron.right.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.ultraThickMaterial)
                    }
                    .disabled(currentRegionIndex == segment.bounds.count - 1)
                }
                .padding()
            }
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(alignment: .center, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(segment.name)
                        .font(.title3.bold())
                    HStack(spacing: 10) {
                        Label("\(tempo)", systemImage: "metronome")
                            .labelStyle(.titleAndIcon)
                            .font(.title3.monospacedDigit())
                            .foregroundStyle(beatPulse ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(HierarchicalShapeStyle.primary))
                            .animation(.easeOut(duration: 0.1), value: beatPulse)
                        if !hasStarted {
                            HStack(spacing: 4) {
                                Button { tempo = max(40, tempo - 5) } label: {
                                    Image(systemName: "minus.circle.fill")
                                }
                                Button { tempo = min(240, tempo + 5) } label: {
                                    Image(systemName: "plus.circle.fill")
                                }
                            }
                            .font(.title3)
                        }
                    }
                }
                Spacer()
                modeControls
            }
            .padding()
        }
        .background(Color(.secondarySystemBackground))
    }

    @ViewBuilder
    private var modeControls: some View {
        switch localMode {
        case .rep:
            repModeControls
        case .time:
            timeModeControls
        }
    }

    private var repModeControls: some View {
        VStack(spacing: 12) {
            Text("\(consecutiveClean)/\(totalReps) clean in a row")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .scaleEffect(flashCounter ? 1.15 : 1.0)
                .animation(.spring(response: 0.3), value: flashCounter)
            HStack(spacing: 18) {
                Button {
                    logRep(.rough)
                } label: {
                    Text("Rough")
                        .font(.title3.bold())
                        .frame(minWidth: 130, minHeight: 56)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(.orange)

                Button {
                    logRep(.clean)
                } label: {
                    Text("Clean")
                        .font(.title3.bold())
                        .frame(minWidth: 130, minHeight: 56)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.accentColor)
            }
        }
    }

    private var timeModeControls: some View {
        VStack(spacing: 10) {
            if !timerActive && !timeModeCompleted {
                Button {
                    startTimer()
                } label: {
                    Label("Start drill", systemImage: "play.fill")
                        .font(.title3.bold())
                        .frame(minWidth: 200, minHeight: 52)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else if timerActive {
                VStack(spacing: 6) {
                    Text(formatTime(timerRemaining))
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                    ProgressView(value: Double(segment.timeModeDurationSeconds - timerRemaining),
                                 total: Double(segment.timeModeDurationSeconds))
                        .frame(width: 220)
                }
            } else {
                VStack(spacing: 8) {
                    Text("How did it feel?").font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        overallButton("Solid", .solid, .green)
                        overallButton("Mixed", .mixed, .yellow)
                        overallButton("Rough", .roughOverall, .orange)
                    }
                }
            }
        }
    }

    private func overallButton(_ label: String, _ result: AttemptResult, _ color: Color) -> some View {
        Button {
            saveTimeMode(result: result)
        } label: {
            Text(label)
                .font(.headline)
                .frame(minWidth: 90, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .tint(color)
    }

    // MARK: - Logic

    private var hasStarted: Bool {
        !repResults.isEmpty || timerActive || timeModeCompleted
    }

    private func logRep(_ result: AttemptResult) {
        repResults.append(result)
        if result == .clean {
            flashCounter.toggle()
            if consecutiveClean >= totalReps {
                let suggested = min(
                    RecommendationEngine.pieceFinalTempo(for: segment, piece: piece),
                    tempo + 5
                )
                completionPrompt = CompletionPrompt(suggestedNext: suggested)
            }
        }
    }

    private func save(with choice: RepChoice) {
        let attempt = Attempt(
            segmentId: segment.id,
            sessionId: state.currentSession?.id ?? UUID(),
            startedAt: startedAt,
            mode: .rep,
            tempo: tempo,
            repResults: repResults,
            consecutiveCleanCount: consecutiveClean
        )
        // The caller applies tempo progression via the engine automatically.
        // For "Hold" or "Done with segment today" we still want the engine to
        // respect the current attempt; we don't override the engine here.
        _ = choice
        onFinished(attempt)
    }

    private func saveTimeMode(result: AttemptResult) {
        timeModeCompleted = true
        let attempt = Attempt(
            segmentId: segment.id,
            sessionId: state.currentSession?.id ?? UUID(),
            startedAt: startedAt,
            mode: .time,
            tempo: tempo,
            durationSeconds: segment.timeModeDurationSeconds - timerRemaining,
            overallResult: result
        )
        onFinished(attempt)
    }

    private func startTimer() {
        timerActive = true
        timerRemaining = segment.timeModeDurationSeconds
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if timerRemaining > 0 {
                timerRemaining -= 1
            } else {
                timer?.invalidate()
                timerActive = false
            }
        }
    }

    private func formatTime(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private func startBeatPulse() {
        beatTask?.cancel()
        beatTask = Task { @MainActor in
            while !Task.isCancelled {
                let interval = 60.0 / Double(max(30, tempo))
                beatPulse.toggle()
                do {
                    try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                } catch {
                    return
                }
            }
        }
    }
}

enum RepChoice {
    case bump
    case hold
    case doneForToday
}

struct RepCompletionPrompt: View {
    let currentTempo: Int
    let suggestedNext: Int
    let finalTarget: Int
    let onChoice: (RepChoice) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("\(currentTempo) BPM — nailed it!")
                .font(.title2.bold())
                .padding(.top, 20)
            Text("Next step?")
                .foregroundStyle(.secondary)
            VStack(spacing: 10) {
                Button {
                    onChoice(.bump)
                } label: {
                    let bumped = min(finalTarget, currentTempo + 5)
                    Text("Bump to \(bumped) BPM next time").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    onChoice(.hold)
                } label: {
                    Text("Hold at \(currentTempo)").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                Button {
                    onChoice(.doneForToday)
                } label: {
                    Text("I'm done with this segment for today").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(.horizontal)
            Spacer()
        }
        .padding()
    }
}
