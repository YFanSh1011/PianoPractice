import SwiftUI
import PDFKit

/// Hi-fi drill screen (§3.3). Dark palette, two-pane layout: the centered
/// focused PDF stage on the left and a 320pt sidebar on the right with
/// tempo, consecutive-clean progress, and a recent-attempts list. A
/// bottom action bar holds the Rough / Clean buttons.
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
    @State private var beatTask: Task<Void, Never>?
    @State private var currentBeat: Int = 0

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

    private var beatsPerMeasure: Int {
        segment.effectiveBeatsPerMeasure(piece: piece)
    }

    private var hasStarted: Bool {
        !repResults.isEmpty || timerActive || timeModeCompleted
    }

    private var recentAttempts: [Attempt] {
        state.attempts(for: segment.id).reversed().prefix(6).map { $0 }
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
                        .frame(width: 320)
                }
                .frame(maxHeight: .infinity)
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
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
        HStack(spacing: 12) {
            Button { onAbort() } label: {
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

            Text(piece.name)
                .font(PPFont.ui(13, weight: .medium))
                .foregroundStyle(Color.ppDarkText2)

            Spacer()

            if state.audioRecorder.isRecording {
                Pill("REC", style: .rec)
            }
            if let session = state.currentSession {
                Pill(elapsedString(since: session.startedAt), style: .live)
            }

            modeSegmented
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color.ppDarkBg2)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.ppDarkLine),
                 alignment: .bottom)
    }

    private var modeSegmented: some View {
        PPSegmentedControl(
            options: [
                .init(id: DrillMode.rep, label: "Rep"),
                .init(id: DrillMode.time, label: "Time"),
            ],
            selection: $localMode
        )
        .frame(width: 140)
        .disabled(hasStarted)
        .opacity(hasStarted ? 0.5 : 1)
    }

    private func elapsedString(since start: Date) -> String {
        let secs = Int(Date().timeIntervalSince(start))
        let m = secs / 60
        let s = secs % 60
        if m >= 60 {
            let h = m / 60
            return String(format: "%d:%02d:%02d", h, m % 60, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    // MARK: - Stage

    private var stage: some View {
        ZStack {
            Color.ppDarkBg
            if segment.bounds.indices.contains(currentRegionIndex) {
                let bounds = segment.bounds[currentRegionIndex]
                FocusedPDFView(pdfFilename: piece.pdfFilename,
                               pageIndex: bounds.pageIndex,
                               focusRect: bounds.rect)
                    .frame(maxWidth: 720)
                    .padding(.vertical, 22)
            }
            if segment.bounds.count > 1 {
                HStack {
                    darkChevron(system: "chevron.left") {
                        currentRegionIndex = max(0, currentRegionIndex - 1)
                    }
                    .disabled(currentRegionIndex == 0)
                    Spacer()
                    Text("Region \(currentRegionIndex + 1) of \(segment.bounds.count)")
                        .font(PPFont.mono(11, weight: .medium))
                        .foregroundStyle(Color.ppDarkText)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())
                    Spacer()
                    darkChevron(system: "chevron.right") {
                        currentRegionIndex = min(segment.bounds.count - 1, currentRegionIndex + 1)
                    }
                    .disabled(currentRegionIndex == segment.bounds.count - 1)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }

    private func darkChevron(system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.ppDarkText)
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                segmentIdentityBlock
                tempoCard
                if localMode == .rep {
                    consecutiveCleanCard
                } else {
                    timeModeCard
                }
                recentAttemptsCard
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 22)
        }
    }

    private var segmentIdentityBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Now drilling")
                .font(PPFont.caption)
                .tracking(1.6)
                .foregroundStyle(Color.ppDarkText2)
            Text(segment.name)
                .font(PPFont.display(22, weight: .medium))
                .foregroundStyle(Color.ppDarkText)
            if let s = segment.barStart, let e = segment.barEnd, s > 0, e > 0 {
                Text(s == e ? "Bar \(s)" : "Bars \(s)-\(e)")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppDarkText2)
            }
        }
    }

    private var tempoCard: some View {
        DarkCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(tempo)")
                        .font(PPFont.mono(64, weight: .semibold))
                        .foregroundStyle(Color.ppDarkText)
                    Text("bpm")
                        .font(PPFont.ui(14))
                        .foregroundStyle(Color.ppDarkText2)
                }
                metronomeDots
                HStack(spacing: 8) {
                    darkStepper(system: "minus") {
                        tempo = max(40, tempo - 5)
                    }
                    .disabled(hasStarted)
                    Spacer()
                    darkStepper(system: "plus") {
                        tempo = min(240, tempo + 5)
                    }
                    .disabled(hasStarted)
                }
                Text("Target \(segment.targetTempo) · Final \(RecommendationEngine.pieceFinalTempo(for: segment, piece: piece)) bpm")
                    .font(PPFont.mono(11))
                    .foregroundStyle(Color.ppDarkText2)
            }
        }
    }

    private var metronomeDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<beatsPerMeasure, id: \.self) { idx in
                let active = currentBeat == idx
                Circle()
                    .fill(
                        idx == 0
                            ? Color.ppAccent2.opacity(active ? 1 : 0.6)
                            : Color.ppAccent.opacity(active ? 1 : 0.25)
                    )
                    .frame(width: 10, height: 10)
                    .scaleEffect(active ? 1.15 : 1.0)
                    .animation(.easeInOut(duration: 0.1), value: active)
            }
        }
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

    private var consecutiveCleanCard: some View {
        DarkCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Consecutive clean")
                    .font(PPFont.caption)
                    .tracking(1.6)
                    .foregroundStyle(Color.ppDarkText2)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(consecutiveClean)")
                        .font(PPFont.mono(36, weight: .semibold))
                        .foregroundStyle(Color.ppDarkText)
                        .scaleEffect(flashCounter ? 1.1 : 1.0)
                        .animation(.spring(response: 0.3), value: flashCounter)
                    Text("/ \(totalReps)")
                        .font(PPFont.mono(20, weight: .regular))
                        .foregroundStyle(Color.ppDarkText2)
                }
                HStack(spacing: 7) {
                    ForEach(0..<totalReps, id: \.self) { idx in
                        Circle()
                            .fill(idx < consecutiveClean ? Color.ppClean : Color.white.opacity(0.15))
                            .frame(width: 10, height: 10)
                    }
                }
            }
        }
    }

    private var timeModeCard: some View {
        DarkCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Duration")
                    .font(PPFont.caption)
                    .tracking(1.6)
                    .foregroundStyle(Color.ppDarkText2)
                Text(formatTime(timerRemaining))
                    .font(PPFont.mono(30, weight: .semibold))
                    .foregroundStyle(Color.ppDarkText)
                ProgressView(
                    value: Double(segment.timeModeDurationSeconds - timerRemaining),
                    total: Double(segment.timeModeDurationSeconds)
                )
                .tint(.ppAccent)
            }
        }
    }

    private var recentAttemptsCard: some View {
        DarkCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Recent attempts")
                    .font(PPFont.caption)
                    .tracking(1.6)
                    .foregroundStyle(Color.ppDarkText2)
                if recentAttempts.isEmpty {
                    Text("No attempts logged yet")
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppDarkText2)
                } else {
                    VStack(spacing: 8) {
                        ForEach(recentAttempts) { attempt in
                            attemptRow(attempt)
                        }
                    }
                }
            }
        }
    }

    private func attemptRow(_ attempt: Attempt) -> some View {
        let outcome: (text: String, color: Color) = {
            switch attempt.mode {
            case .rep:
                let reps = attempt.repResults ?? []
                let clean = reps.filter { $0 == .clean }.count
                let majority = reps.count > 0 && Double(clean) / Double(reps.count) >= 0.6
                return (majority ? "Clean" : "Rough", majority ? .ppClean : .ppRough)
            case .time:
                switch attempt.overallResult {
                case .solid: return ("Solid", .ppClean)
                case .mixed: return ("Mixed", .ppMixed)
                case .roughOverall: return ("Rough", .ppRough)
                default: return ("—", .ppMuted)
                }
            }
        }()
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return HStack(spacing: 8) {
            Circle().fill(outcome.color).frame(width: 7, height: 7)
            Text(outcome.text)
                .font(PPFont.ui(12, weight: .medium))
                .foregroundStyle(Color.ppDarkText)
            Spacer()
            Text("\(attempt.tempo) bpm")
                .font(PPFont.mono(11))
                .foregroundStyle(Color.ppDarkText2)
            Text("·").foregroundStyle(Color.ppDarkText2)
            Text(fmt.localizedString(for: attempt.startedAt, relativeTo: Date()))
                .font(PPFont.mono(11))
                .foregroundStyle(Color.ppDarkText2)
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        Group {
            if localMode == .rep {
                repBottomBar
            } else {
                timeBottomBar
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(Color.ppDarkBg2)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.ppDarkLine),
                 alignment: .top)
    }

    private var repBottomBar: some View {
        HStack(spacing: 14) {
            Text("Tap Clean after each clean pass. \(consecutiveClean == totalReps ? "Target hit!" : "Need \(totalReps - consecutiveClean) more")")
                .font(PPFont.ui(13))
                .foregroundStyle(Color.ppDarkText2)
                .lineLimit(2)
            Spacer()
            darkButton("Rough", tint: .ppRough, filled: false) {
                logRep(.rough)
            }
            .frame(minWidth: 140, minHeight: 54)
            darkButton("✓ Clean", tint: .ppClean, filled: true) {
                logRep(.clean)
            }
            .frame(minWidth: 170, minHeight: 54)
        }
    }

    private var timeBottomBar: some View {
        HStack(spacing: 14) {
            if !timerActive && !timeModeCompleted {
                Spacer()
                darkButton("▶ Start drill", tint: .ppAccent, filled: true) {
                    startTimer()
                }
                .frame(minWidth: 220, minHeight: 54)
                Spacer()
            } else if timerActive {
                Text("Drilling for \(segment.timeModeDurationSeconds)s · \(formatTime(timerRemaining)) remaining")
                    .font(PPFont.ui(13))
                    .foregroundStyle(Color.ppDarkText2)
                Spacer()
            } else {
                Text("How did that feel?")
                    .font(PPFont.ui(13))
                    .foregroundStyle(Color.ppDarkText2)
                Spacer()
                HStack(spacing: 10) {
                    darkButton("Solid", tint: .ppClean, filled: true) { saveTimeMode(result: .solid) }
                    darkButton("Mixed", tint: .ppMixed, filled: true) { saveTimeMode(result: .mixed) }
                    darkButton("Rough", tint: .ppRough, filled: true) { saveTimeMode(result: .roughOverall) }
                }
            }
        }
    }

    private func darkButton(_ title: String, tint: Color, filled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(PPFont.ui(15, weight: .semibold))
                .foregroundStyle(filled ? .white : tint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(filled ? tint : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(filled ? tint : tint.opacity(0.5), lineWidth: 1.5)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Logic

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
                currentBeat = (currentBeat + 1) % beatsPerMeasure
                do {
                    try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                } catch {
                    return
                }
            }
        }
    }
}

// MARK: - DarkCard helper

private struct DarkCard<Content: View>: View {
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

// MARK: - Rep completion prompt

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
        VStack(spacing: 14) {
            Text("\(currentTempo) BPM — nailed it!")
                .font(PPFont.display(22, weight: .medium))
                .padding(.top, 20)
            Text("Next step?")
                .font(PPFont.small)
                .foregroundStyle(Color.ppMuted)
            VStack(spacing: 10) {
                PPButton("Bump to \(min(finalTarget, currentTempo + 5)) BPM next time",
                         style: .accent, size: .lg) {
                    onChoice(.bump)
                }
                .frame(maxWidth: .infinity)
                PPButton("Hold at \(currentTempo)", style: .default, size: .lg) {
                    onChoice(.hold)
                }
                .frame(maxWidth: .infinity)
                PPButton("I'm done with this section for today",
                         style: .default, size: .lg) {
                    onChoice(.doneForToday)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal)
            Spacer()
        }
        .padding()
    }
}
