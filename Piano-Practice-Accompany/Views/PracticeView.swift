import SwiftUI

/// Practice page with PDF viewer and one-tap rep flow
struct PracticeView: View {
    @ObservedObject var dataManager: DataManager
    let session: PracticeSession
    let pdfURL: URL

    @State private var currentTempo: Int
    @State private var repetitions: [RepetitionOutcome] = []
    @State private var elapsedTime: TimeInterval = 0
    @State private var timer: Timer?
    @State private var consecutiveClean: Int = 0
    @State private var maxConsecutiveClean: Int = 0
    @State private var stabilityReached = false
    @State private var stabilityMessage: String? = nil
    @State private var isAutoCompleting = false
    @State private var showStabilityChoice = false
    @State private var dynamicCriterion: Int = 3

    var onExit: () -> Void = {}
    var onComplete: () -> Void = {}

    init(dataManager: DataManager, session: PracticeSession, pdfURL: URL, onExit: @escaping () -> Void = {}, onComplete: @escaping () -> Void = {}) {
        self.dataManager = dataManager
        self.session = session
        self.pdfURL = pdfURL
        self.onExit = onExit
        self.onComplete = onComplete
        _currentTempo = State(initialValue: session.tempo)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar with timer and exit
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                        .font(.system(size: 14))
                        .foregroundColor(DesignTokens.Colors.textMuted)

                    Text(formattedTime)
                        .font(.custom(DesignTokens.Typography.fontMono, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }
                .padding(16)

                Spacer()

                Button(action: onExit) {
                    Image(systemName: "xmark")
                        .font(.system(size: 20))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(16)
                }
                .buttonStyle(.plain)
            }

            practiceStateView
        }
        .background(DesignTokens.Colors.bgPrimary)
        .onAppear {
            startTimer()
            computeDynamicCriterion()
        }
        .onDisappear {
            stopTimer()
        }
    }

    private var formattedTime: String {
        let minutes = Int(elapsedTime) / 60
        let seconds = Int(elapsedTime) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            elapsedTime += 1
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Practice State (one-tap flow)
    private var practiceStateView: some View {
        HStack(spacing: 24) {
            // PDF Section
            VStack(spacing: 0) {
                MusicSheetViewer(
                    pdfURL: pdfURL,
                    highlightedBars: session.barsRange,
                    barSelection: session.barSelection
                )
            }

            // Controls Panel
            VStack(spacing: 24) {
                // Tempo Section
                VStack(alignment: .center, spacing: 12) {
                    Text("TEMPO")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 11))
                        .fontWeight(.medium)
                        .kerning(1.5)
                        .foregroundColor(DesignTokens.Colors.textMuted)

                    HStack(spacing: 20) {
                        Button(action: { currentTempo = max(20, currentTempo - 5) }) {
                            Image(systemName: "minus")
                                .font(.system(size: 16))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                )
                        }

                        Text("\(currentTempo)")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 32))
                            .fontWeight(.light)
                            .kerning(0.5)
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                            .frame(minWidth: 60)

                        Button(action: { currentTempo = min(200, currentTempo + 5) }) {
                            Image(systemName: "plus")
                                .font(.system(size: 16))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                )
                        }
                    }

                    Text("BPM")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }

                // Metronome
                MetronomeView(bpm: currentTempo)

                // Adaptive Repetition Tracker
                AdaptiveRepetitionTracker(
                    repetitions: repetitions,
                    consecutiveClean: consecutiveClean,
                    stabilityCriterion: dynamicCriterion,
                    stabilityReached: stabilityReached
                )

                // Quality %
                if !repetitions.isEmpty {
                    let cleanCount = repetitions.filter { $0 == .clean }.count
                    let density = Double(cleanCount) / Double(repetitions.count)
                    HStack(spacing: 6) {
                        Text("Quality:")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                        Text("\(Int(density * 100))%")
                            .font(.custom(DesignTokens.Typography.fontMono, size: 13))
                            .fontWeight(.medium)
                            .foregroundColor(density >= 0.7 ? DesignTokens.Colors.accentPrimary : DesignTokens.Colors.textSecondary)
                    }
                }

                // Stability choice (after hitting criterion)
                if showStabilityChoice {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 14))
                                .foregroundColor(DesignTokens.Colors.accentPrimary)

                            Text("Stable! \(dynamicCriterion)/\(dynamicCriterion) clean in a row")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                        }

                        HStack(spacing: 12) {
                            Button(action: { completeAfterStability() }) {
                                Text("Complete Segment")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                    .fontWeight(.medium)
                                    .foregroundColor(DesignTokens.Colors.textInverted)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(DesignTokens.Colors.accentPrimary)
                                    .cornerRadius(DesignTokens.Radius.sm)
                            }
                            .buttonStyle(.plain)

                            Button(action: { continuePracticing() }) {
                                Text("Continue")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                    .fontWeight(.medium)
                                    .foregroundColor(DesignTokens.Colors.textSecondary)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(DesignTokens.Colors.bgElevated)
                    .cornerRadius(DesignTokens.Radius.sm)
                } else if let message = stabilityMessage {
                    // Stability message (transient)
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 14))
                            .foregroundColor(DesignTokens.Colors.accentPrimary)

                        Text(message)
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(DesignTokens.Colors.bgElevated)
                    .cornerRadius(DesignTokens.Radius.sm)
                }

                // Rep buttons: Good / OK / Rough
                if !showStabilityChoice {
                    VStack(spacing: 16) {
                        HStack(spacing: 12) {
                            // Good — filled accent
                            Button(action: { addRepetition(.clean) }) {
                                Text("Good")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                    .fontWeight(.medium)
                                    .foregroundColor(DesignTokens.Colors.textInverted)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(DesignTokens.Colors.accentPrimary)
                                    .cornerRadius(DesignTokens.Radius.md)
                            }
                            .buttonStyle(.plain)

                            // OK — filled secondary
                            Button(action: { addRepetition(.mixed) }) {
                                Text("OK")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                    .fontWeight(.medium)
                                    .foregroundColor(DesignTokens.Colors.textInverted)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(DesignTokens.Colors.textSecondary)
                                    .cornerRadius(DesignTokens.Radius.md)
                            }
                            .buttonStyle(.plain)

                            // Rough — outline muted
                            Button(action: { addRepetition(.fail) }) {
                                Text("Rough")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                    .fontWeight(.medium)
                                    .foregroundColor(DesignTokens.Colors.textMuted)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }

                        // Move On button (appears after 5+ reps without stability)
                        if repetitions.count >= 5 && !stabilityReached {
                            Button(action: { moveOn() }) {
                                HStack(spacing: 8) {
                                    Text("Move On")
                                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                        .fontWeight(.medium)

                                    Text("(best: \(maxConsecutiveClean)/\(dynamicCriterion))")
                                        .font(.custom(DesignTokens.Typography.fontMono, size: 12))
                                }
                                .foregroundColor(DesignTokens.Colors.textMuted)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .overlay(
                                    RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                        .strokeBorder(DesignTokens.Colors.borderSubtle, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        // Done button
                        Button(action: { finishManually() }) {
                            Text("Done")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .fontWeight(.medium)
                                .kerning(0.3)
                                .foregroundColor(DesignTokens.Colors.textInverted)
                                .frame(width: 200, height: 44)
                                .background(repetitions.isEmpty ? DesignTokens.Colors.textMuted.opacity(0.3) : DesignTokens.Colors.accentPrimary)
                                .cornerRadius(DesignTokens.Radius.md)
                        }
                        .buttonStyle(.plain)
                        .disabled(repetitions.isEmpty)
                    }
                }

                Spacer()
            }
            .frame(width: 240)
        }
        .padding(.init(top: 24, leading: 32, bottom: 32, trailing: 32))
    }

    // MARK: - Helper Functions

    private func computeDynamicCriterion() {
        let barProgressMap = dataManager.getBarProgress(for: session.piece.id)
        let bars = ProgressTracker.parseBarsRange(session.barsRange)
        if let firstBar = bars.first, let progress = barProgressMap[firstBar] {
            dynamicCriterion = ProgressTracker.stabilityCriterion(for: progress)
        } else {
            dynamicCriterion = 5 // New bar default
        }
    }

    private func addRepetition(_ outcome: RepetitionOutcome) {
        repetitions.append(outcome)

        if outcome == .clean {
            consecutiveClean += 1
        } else {
            consecutiveClean = 0
        }

        maxConsecutiveClean = max(maxConsecutiveClean, consecutiveClean)

        // Show stability choice when criterion met
        if consecutiveClean >= dynamicCriterion && !showStabilityChoice {
            stabilityReached = true
            showStabilityChoice = true
        }
    }

    private func completeAfterStability() {
        showStabilityChoice = false
        saveSessionData("Clean", maxConsecutiveClean: maxConsecutiveClean, criterion: dynamicCriterion)
        onComplete()
    }

    private func continuePracticing() {
        showStabilityChoice = false
        stabilityReached = false
        consecutiveClean = 0
        stabilityMessage = "Continuing..."
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            stabilityMessage = nil
        }
    }

    private func moveOn() {
        let completionRatio = Double(maxConsecutiveClean) / Double(dynamicCriterion)
        let outcome = completionRatio >= 0.5 ? "Partial" : "Mixed"
        saveSessionData(outcome, maxConsecutiveClean: maxConsecutiveClean, criterion: dynamicCriterion)
        onComplete()
    }

    private func finishManually() {
        guard !repetitions.isEmpty, !isAutoCompleting else { return }

        let cleanCount = repetitions.filter { $0 == .clean }.count
        let density = Double(cleanCount) / Double(repetitions.count)

        let outcome: String
        if density >= 0.7 {
            outcome = "Clean"
        } else if density >= 0.4 {
            outcome = "Mixed"
        } else {
            outcome = "Fail"
        }

        saveSessionData(outcome, maxConsecutiveClean: maxConsecutiveClean, criterion: dynamicCriterion)
        onComplete()
    }

    private func saveSessionData(_ outcome: String, maxConsecutiveClean: Int? = nil, criterion: Int? = nil) {
        let logEntry = PracticeLogEntry(
            pieceId: session.piece.id,
            date: Date(),
            barsRange: session.barsRange,
            tempo: currentTempo,
            outcome: outcome
        )
        dataManager.addPracticeLog(logEntry)

        let practicedBars = ProgressTracker.parseBarsRange(session.barsRange)
        var currentBarProgress = dataManager.getBarProgress(for: session.piece.id)

        for barNum in practicedBars {
            if let existingBar = currentBarProgress[barNum] {
                currentBarProgress[barNum] = ProgressTracker.updateBarProgress(
                    bar: existingBar,
                    outcome: outcome,
                    tempo: currentTempo,
                    maxConsecutiveClean: maxConsecutiveClean,
                    criterion: criterion
                )
            } else {
                let newBar = BarProgress(
                    barNumber: barNum,
                    state: .new,
                    practiceCount: 0,
                    lastPracticed: nil,
                    successfulReps: 0,
                    totalReps: 0,
                    nextReviewDate: nil,
                    intervalDays: 0
                )
                currentBarProgress[barNum] = ProgressTracker.updateBarProgress(
                    bar: newBar,
                    outcome: outcome,
                    tempo: currentTempo,
                    maxConsecutiveClean: maxConsecutiveClean,
                    criterion: criterion
                )
            }
        }

        dataManager.updateBarProgress(for: session.piece.id, bars: currentBarProgress)
    }
}

// MARK: - Outcome Button (Small) — kept for compatibility
struct OutcomeButton: View {
    enum OutcomeType {
        case clean, mixed, fail

        var icon: String {
            switch self {
            case .clean: return "checkmark"
            case .mixed: return "minus"
            case .fail: return "xmark"
            }
        }

        var label: String {
            switch self {
            case .clean: return "Clean"
            case .mixed: return "Mixed"
            case .fail: return "Fail"
            }
        }
    }

    let type: OutcomeType
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: type.icon)
                    .font(.system(size: 18))
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                Text(type.label)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Outcome Button (Large) — kept for compatibility
struct OutcomeButtonLarge: View {
    let type: OutcomeButton.OutcomeType
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(circleColor)
                        .frame(width: 72, height: 72)
                        .overlay(
                            Circle()
                                .strokeBorder(borderColor, lineWidth: borderWidth)
                        )

                    Image(systemName: type.icon)
                        .font(.system(size: 28))
                        .foregroundColor(iconColor)
                }

                Text(type.label)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                    .fontWeight(.medium)
                    .kerning(0.3)
                    .foregroundColor(DesignTokens.Colors.textPrimary)
            }
        }
        .buttonStyle(.plain)
    }

    private var circleColor: Color {
        switch type {
        case .clean:
            return DesignTokens.Colors.accentPrimary
        case .mixed:
            return DesignTokens.Colors.textSecondary
        case .fail:
            return Color.clear
        }
    }

    private var borderColor: Color {
        type == .fail ? DesignTokens.Colors.textMuted : Color.clear
    }

    private var borderWidth: CGFloat {
        type == .fail ? 2 : 0
    }

    private var iconColor: Color {
        type == .fail ? DesignTokens.Colors.textMuted : DesignTokens.Colors.textInverted
    }
}

#Preview("Practice State") {
    if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
        PracticeView(
            dataManager: DataManager.shared,
            session: .mock,
            pdfURL: pdfURL,
            onExit: { print("Exit") },
            onComplete: { print("Complete") }
        )
        .frame(width: 1024, height: 768)
    } else {
        Text("PDF not found")
    }
}
