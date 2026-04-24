import SwiftUI
import PDFKit

/// Drill screen — light palette. Left pane is the focused score taking
/// the full pane. Right sidebar has the segment identity, the Rough /
/// Clean (or Solid / Mixed / Rough) action buttons at the top,
/// tempo + consecutive-clean cards, and the recent-attempts list.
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

    @State private var showResetTempoConfirm = false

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

    private var beatGrouping: [Int] {
        // Segment-level override isn't exposed in v1.5, so grouping follows
        // the piece. If the segment has a custom beatsPerMeasureOverride
        // that disagrees with the piece numerator, fall back to the
        // canonical default for that numerator so accent placement stays
        // consistent with the visible dots.
        if segment.beatsPerMeasureOverride != nil,
           segment.beatsPerMeasureOverride != piece.beatsPerMeasure {
            return Piece.defaultBeatGrouping(forBeatsPerMeasure: beatsPerMeasure)
        }
        return piece.resolvedBeatGrouping
    }

    private var hasStarted: Bool {
        !repResults.isEmpty || timerActive || timeModeCompleted
    }

    private var recentAttempts: [Attempt] {
        state.attempts(for: segment.id).reversed().prefix(6).map { $0 }
    }

    var body: some View {
        ZStack {
            Color.ppBg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                HStack(alignment: .top, spacing: 0) {
                    stage
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Rectangle()
                        .frame(width: 1)
                        .foregroundStyle(Color.ppLine)
                    sidebar
                        .frame(width: 340)
                        .background(Color.ppPaper)
                }
                .frame(maxHeight: .infinity)
            }
        }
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
            PPButton(.default, size: .sm) {
                onAbort()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "xmark")
                    Text("End session")
                }
            }

            Spacer()

            Text(piece.name)
                .font(PPFont.ui(13, weight: .medium))
                .foregroundStyle(Color.ppMuted)

            Spacer()

            if state.audioRecorder.isRecording {
                Pill("REC", style: .rec)
            }
            if let session = state.currentSession {
                Pill(elapsedString(since: session.startedAt), style: .live)
            }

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
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color.ppPaper)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.ppLine),
                 alignment: .bottom)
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

    // MARK: - Stage — the score pane, full width & full height

    private var stage: some View {
        ZStack {
            Color.ppPaper2
            if segment.bounds.indices.contains(currentRegionIndex) {
                let bounds = segment.bounds[currentRegionIndex]
                FocusedPDFView(pdfFilename: piece.pdfFilename,
                               pageIndex: bounds.pageIndex,
                               focusRect: bounds.rect,
                               allRegions: segment.bounds)
                    .padding(.vertical, 16)
                    .padding(.horizontal, 16)
            }
            if segment.bounds.count > 1 {
                VStack {
                    HStack {
                        chevronButton(system: "chevron.left") {
                            currentRegionIndex = max(0, currentRegionIndex - 1)
                        }
                        .disabled(currentRegionIndex == 0)
                        Spacer()
                        Text("Region \(currentRegionIndex + 1) of \(segment.bounds.count)")
                            .font(PPFont.mono(11, weight: .medium))
                            .foregroundStyle(Color.ppInk2)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Color.ppPaper)
                            .overlay(Capsule().strokeBorder(Color.ppLine, lineWidth: 1))
                            .clipShape(Capsule())
                        Spacer()
                        chevronButton(system: "chevron.right") {
                            currentRegionIndex = min(segment.bounds.count - 1, currentRegionIndex + 1)
                        }
                        .disabled(currentRegionIndex == segment.bounds.count - 1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    Spacer()
                }
            }
        }
    }

    private func chevronButton(system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.ppInk2)
                .frame(width: 34, height: 34)
                .background(Color.ppPaper)
                .overlay(Circle().strokeBorder(Color.ppLine, lineWidth: 1))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                segmentIdentityBlock
                actionButtons
                tempoCard
                if localMode == .rep {
                    consecutiveCleanCard
                } else {
                    timeModeCard
                }
                recentAttemptsCard
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
    }

    private var segmentIdentityBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Now drilling").ppSectionLabel()
            Text(segment.name)
                .font(PPFont.display(22, weight: .medium))
                .foregroundStyle(Color.ppInk)
                .lineLimit(2)
            if let s = segment.barStart, let e = segment.barEnd, s > 0, e > 0 {
                Text(s == e ? "Bar \(s)" : "Bars \(s)-\(e)")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            }
        }
    }

    // MARK: - Action buttons (moved into the sidebar, compact)

    @ViewBuilder
    private var actionButtons: some View {
        switch localMode {
        case .rep:
            repActionButtons
        case .time:
            timeActionButtons
        }
    }

    private var repActionButtons: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(consecutiveClean == totalReps
                 ? "Target hit — tap Clean to finish"
                 : "Tap after each rep")
                .font(PPFont.small)
                .foregroundStyle(Color.ppMuted)
            HStack(spacing: 10) {
                Button {
                    logRep(.rough)
                } label: {
                    Text("Rough")
                        .font(PPFont.ui(14, weight: .semibold))
                        .foregroundStyle(Color.ppRough)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Color.ppRough.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                                .strokeBorder(Color.ppRough.opacity(0.4), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    logRep(.clean)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                        Text("Clean")
                    }
                    .font(PPFont.ui(14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(Color.ppClean)
                    .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var timeActionButtons: some View {
        if !timerActive && !timeModeCompleted {
            PPButton(.accent, size: .lg) {
                startTimer()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text("Start drill")
                }
                .frame(maxWidth: .infinity)
            }
        } else if timerActive {
            VStack(alignment: .leading, spacing: 4) {
                Text("Drilling")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
                Text("\(formatTime(timerRemaining)) remaining")
                    .font(PPFont.mono(14, weight: .medium))
                    .foregroundStyle(Color.ppInk)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("How did that feel?")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
                HStack(spacing: 8) {
                    overallButton("Solid", .solid, tint: .ppClean, filled: true)
                    overallButton("Mixed", .mixed, tint: .ppMixed, filled: false)
                    overallButton("Rough", .roughOverall, tint: .ppRough, filled: false)
                }
            }
        }
    }

    private func overallButton(_ title: String, _ result: AttemptResult,
                               tint: Color, filled: Bool) -> some View {
        Button {
            saveTimeMode(result: result)
        } label: {
            Text(title)
                .font(PPFont.ui(13, weight: .semibold))
                .foregroundStyle(filled ? .white : tint)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(filled ? tint : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                        .strokeBorder(tint.opacity(filled ? 1 : 0.4), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Cards

    private var tempoCard: some View {
        Card(.tight) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(tempo)")
                        .font(PPFont.mono(42, weight: .semibold))
                        .foregroundStyle(Color.ppInk)
                    Text("bpm")
                        .font(PPFont.ui(13))
                        .foregroundStyle(Color.ppMuted)
                }
                metronomeDots
                // Stepper row. When hasStarted, the buttons stay disabled
                // (data-integrity guard — don't mix tempos mid-set), and a
                // transparent overlay captures taps to surface the reset
                // affordance.
                HStack(spacing: 8) {
                    lightStepper(system: "minus") {
                        tempo = max(40, tempo - 5)
                    }
                    .disabled(hasStarted)
                    Spacer()
                    lightStepper(system: "plus") {
                        tempo = min(240, tempo + 5)
                    }
                    .disabled(hasStarted)
                }
                .overlay {
                    if hasStarted {
                        // Eat taps over the whole stepper row so the user
                        // lands on the confirmation instead of hitting
                        // greyed, unresponsive buttons.
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { showResetTempoConfirm = true }
                            .accessibilityLabel("Tempo locked. Tap to reset set and change tempo.")
                            .accessibilityAddTraits(.isButton)
                    }
                }
                if hasStarted {
                    Button {
                        showResetTempoConfirm = true
                    } label: {
                        Text("Locked — tap to reset set")
                            .font(PPFont.small)
                            .foregroundStyle(Color.ppMuted)
                    }
                    .buttonStyle(.plain)
                }
                Text("Target \(segment.targetTempo) · Final \(RecommendationEngine.pieceFinalTempo(for: segment, piece: piece)) bpm")
                    .font(PPFont.mono(11))
                    .foregroundStyle(Color.ppMuted)
            }
        }
        .confirmationDialog("Reset set and change tempo?",
                            isPresented: $showResetTempoConfirm,
                            titleVisibility: .visible) {
            Button("Reset", role: .destructive) {
                resetSet()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clears pending reps and stops the running timer. No attempt is saved.")
        }
    }

    private var metronomeDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<beatsPerMeasure, id: \.self) { idx in
                let active = currentBeat == idx
                Circle()
                    .fill(
                        idx == 0
                            ? Color.ppAccent2.opacity(active ? 1 : 0.4)
                            : Color.ppAccent.opacity(active ? 1 : 0.15)
                    )
                    .frame(width: 9, height: 9)
                    .scaleEffect(active ? 1.15 : 1.0)
                    .animation(.easeInOut(duration: 0.1), value: active)
            }
        }
    }

    private func lightStepper(system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.ppInk2)
                .frame(width: 28, height: 28)
                .background(Color.ppPaper2)
                .overlay(Circle().strokeBorder(Color.ppLine, lineWidth: 1))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var consecutiveCleanCard: some View {
        Card(.tight) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Consecutive clean").ppSectionLabel()
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(consecutiveClean)")
                        .font(PPFont.mono(30, weight: .semibold))
                        .foregroundStyle(Color.ppInk)
                        .scaleEffect(flashCounter ? 1.1 : 1.0)
                        .animation(.spring(response: 0.3), value: flashCounter)
                    Text("/ \(totalReps)")
                        .font(PPFont.mono(18, weight: .regular))
                        .foregroundStyle(Color.ppMuted)
                }
                HStack(spacing: 6) {
                    ForEach(0..<totalReps, id: \.self) { idx in
                        Circle()
                            .fill(idx < consecutiveClean ? Color.ppClean : Color.ppLine)
                            .frame(width: 9, height: 9)
                    }
                }
            }
        }
    }

    private var timeModeCard: some View {
        Card(.tight) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Duration").ppSectionLabel()
                Text(formatTime(timerRemaining))
                    .font(PPFont.mono(26, weight: .semibold))
                    .foregroundStyle(Color.ppInk)
                ProgressView(
                    value: Double(segment.timeModeDurationSeconds - timerRemaining),
                    total: Double(segment.timeModeDurationSeconds)
                )
                .tint(.ppAccent)
            }
        }
    }

    private var recentAttemptsCard: some View {
        Card(.tight) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recent attempts").ppSectionLabel()
                if recentAttempts.isEmpty {
                    Text("No attempts logged yet")
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppMuted)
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
                .foregroundStyle(Color.ppInk)
            Spacer()
            Text("\(attempt.tempo) bpm")
                .font(PPFont.mono(11))
                .foregroundStyle(Color.ppMuted)
            Text("·").foregroundStyle(Color.ppLineStrong)
            Text(fmt.localizedString(for: attempt.startedAt, relativeTo: Date()))
                .font(PPFont.mono(11))
                .foregroundStyle(Color.ppMuted)
        }
    }

    // MARK: - Logic

    private func logRep(_ result: AttemptResult) {
        repResults.append(result)
        if result == .clean {
            flashCounter.toggle()
            if consecutiveClean >= totalReps {
                let suggested = RecommendationEngine.bumpedTempo(
                    for: segment, currentTempo: tempo, piece: piece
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
        // Persist the user's tempo-advancement choice BEFORE onFinished so any
        // listener that re-reads the segment sees the new tempo. .hold and
        // .doneForToday leave the tempo unchanged.
        if choice == .bump,
           var fresh = state.segment(for: segment.id) {
            fresh.currentTempo = RecommendationEngine.bumpedTempo(
                for: fresh, currentTempo: fresh.currentTempo, piece: piece
            )
            state.updateSegment(fresh)
        }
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

    /// User-initiated reset triggered from the locked tempo controls.
    /// Returns the drill to the "before first rep" state so the user can
    /// pick a different tempo. No `Attempt` is saved.
    private func resetSet() {
        timer?.invalidate()
        timer = nil
        timerActive = false
        timeModeCompleted = false
        timerRemaining = segment.timeModeDurationSeconds
        repResults.removeAll()
        startedAt = Date()
    }

    private func formatTime(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private func startBeatPulse() {
        beatTask?.cancel()
        currentBeat = 0
        beatTask = Task { @MainActor in
            // Shared counter for the visual dot AND the audio click — no
            // parallel scheduler on MetronomeService, so drift is
            // impossible by construction.
            var nextBeat = 0
            while !Task.isCancelled {
                let beats = max(1, beatsPerMeasure)
                let grouping = beatGrouping
                currentBeat = nextBeat
                metronome.playClick(atBeatIndex: nextBeat, grouping: grouping)
                nextBeat = (nextBeat + 1) % beats
                let interval = 60.0 / Double(max(30, tempo))
                do {
                    try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                } catch {
                    return
                }
            }
        }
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
