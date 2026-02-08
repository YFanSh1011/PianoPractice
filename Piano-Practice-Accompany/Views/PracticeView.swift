import SwiftUI

/// Practice page with PDF viewer and controls
struct PracticeView: View {
    @ObservedObject var dataManager: DataManager
    let session: PracticeSession
    let pdfURL: URL

    @State private var currentTempo: Int
    @State private var repetitions: [RepetitionOutcome] = []
    @State private var showingOutcomePrompt = false
    @State private var elapsedTime: TimeInterval = 0
    @State private var timer: Timer?
    @State private var consecutiveClean: Int = 0
    @State private var stabilityReached = false
    @State private var stabilityMessage: String? = nil

    /// Stability criterion: number of consecutive Clean reps needed
    private let stabilityCriterion = 3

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
                // Subtle timer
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

            if showingOutcomePrompt {
                outcomeStateView
            } else {
                practiceStateView
            }
        }
        .background(DesignTokens.Colors.bgPrimary)
        .onAppear {
            startTimer()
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

    // MARK: - Practice State (with adaptive rep tracking)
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
            VStack(spacing: 32) {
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

                // Adaptive Repetition Tracker
                AdaptiveRepetitionTracker(
                    repetitions: repetitions,
                    consecutiveClean: consecutiveClean,
                    stabilityCriterion: stabilityCriterion,
                    stabilityReached: stabilityReached
                )

                // Stability message
                if let message = stabilityMessage {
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

                // Correctness density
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

                // Action Section
                VStack(spacing: 20) {
                    // Per-rep outcome buttons
                    HStack(spacing: 16) {
                        OutcomeButton(type: .clean) {
                            addRepetition(.clean)
                        }
                        OutcomeButton(type: .mixed) {
                            addRepetition(.mixed)
                        }
                        OutcomeButton(type: .fail) {
                            addRepetition(.fail)
                        }
                    }

                    // Divider
                    Rectangle()
                        .fill(DesignTokens.Colors.borderSubtle)
                        .frame(width: 160, height: 1)

                    // Complete Set button
                    Button(action: {
                        showingOutcomePrompt = true
                    }) {
                        Text(stabilityReached ? "Finish — Stable!" : "Complete Set")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .fontWeight(.medium)
                            .kerning(0.3)
                            .foregroundColor(DesignTokens.Colors.textInverted)
                            .frame(width: 160, height: 44)
                            .background(stabilityReached ? DesignTokens.Colors.accentPrimary : DesignTokens.Colors.accentPrimary)
                            .cornerRadius(DesignTokens.Radius.md)
                    }
                }

                Spacer()
            }
            .frame(width: 240)
        }
        .padding(.init(top: 24, leading: 32, bottom: 32, trailing: 32))
    }

    // MARK: - Outcome State (large PDF with bottom prompt)
    private var outcomeStateView: some View {
        ZStack(alignment: .bottom) {
            // Large PDF viewer
            MusicSheetViewer(
                pdfURL: pdfURL,
                highlightedBars: "",
                barSelection: session.barSelection
            )
            .padding(.init(top: 40, leading: 80, bottom: 160, trailing: 80))

            // Bottom prompt
            VStack(spacing: 16) {
                // Show session quality summary
                if !repetitions.isEmpty {
                    let cleanCount = repetitions.filter { $0 == .clean }.count
                    let mixedCount = repetitions.filter { $0 == .mixed }.count
                    let failCount = repetitions.filter { $0 == .fail }.count
                    Text("\(repetitions.count) reps: \(cleanCount) clean, \(mixedCount) mixed, \(failCount) fail")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }

                HStack(spacing: 64) {
                    OutcomeButtonLarge(type: .clean) {
                        handleOutcome(.clean)
                    }
                    OutcomeButtonLarge(type: .mixed) {
                        handleOutcome(.mixed)
                    }
                    OutcomeButtonLarge(type: .fail) {
                        handleOutcome(.fail)
                    }
                }
            }
            .frame(height: 180)
            .frame(maxWidth: .infinity)
            .background(DesignTokens.Colors.bgPrimary)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(DesignTokens.Colors.borderSubtle)
                    .frame(height: 1)
            }
            .padding(.vertical, 40)
        }
        .background(DesignTokens.Colors.bgSurface)
    }

    // MARK: - Helper Functions
    private func addRepetition(_ outcome: RepetitionOutcome) {
        repetitions.append(outcome)

        // Track consecutive clean reps for stability criterion
        if outcome == .clean {
            consecutiveClean += 1
        } else {
            consecutiveClean = 0
        }

        // Check if stability criterion is met
        if consecutiveClean >= stabilityCriterion && !stabilityReached {
            stabilityReached = true
            stabilityMessage = "Stable for today! Revisit in a few days for best retention."
        }
    }

    private func handleOutcome(_ outcome: RepetitionOutcome) {
        // Determine overall outcome: use the per-rep data if available
        let outcomeString: String
        if !repetitions.isEmpty {
            // Use per-rep data to determine overall outcome
            let cleanCount = repetitions.filter { $0 == .clean }.count
            let density = Double(cleanCount) / Double(repetitions.count)
            if density >= 0.7 {
                outcomeString = "Clean"
            } else if density >= 0.4 {
                outcomeString = "Mixed"
            } else {
                outcomeString = "Fail"
            }
        } else {
            // Fall back to the button they pressed
            switch outcome {
            case .clean:
                outcomeString = "Clean"
            case .mixed:
                outcomeString = "Mixed"
            case .fail:
                outcomeString = "Fail"
            default:
                outcomeString = "Mixed"
            }
        }

        // Create practice log entry
        let logEntry = PracticeLogEntry(
            pieceId: session.piece.id,
            date: Date(),
            barsRange: session.barsRange,
            tempo: currentTempo,
            outcome: outcomeString
        )
        dataManager.addPracticeLog(logEntry)

        // Update bar progress
        let practicedbars = ProgressTracker.parseBarsRange(session.barsRange)
        var currentBarProgress = dataManager.getBarProgress(for: session.piece.id)

        for barNum in practicedbars {
            if let existingBar = currentBarProgress[barNum] {
                currentBarProgress[barNum] = ProgressTracker.updateBarProgress(
                    bar: existingBar,
                    outcome: outcomeString
                )
            } else {
                // Initialize bar if not found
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
                    outcome: outcomeString
                )
            }
        }

        dataManager.updateBarProgress(for: session.piece.id, bars: currentBarProgress)

        onComplete()
    }
}

// MARK: - Adaptive Repetition Tracker
/// Shows per-rep outcomes and progress toward stability criterion
struct AdaptiveRepetitionTracker: View {
    let repetitions: [RepetitionOutcome]
    let consecutiveClean: Int
    let stabilityCriterion: Int
    let stabilityReached: Bool

    var body: some View {
        VStack(alignment: .center, spacing: 16) {
            // Label
            Text("REPETITIONS")
                .font(.custom(DesignTokens.Typography.fontInterface, size: 11))
                .fontWeight(.medium)
                .kerning(1.5)
                .foregroundColor(DesignTokens.Colors.textMuted)

            // Outcome circles (show all reps done so far)
            if repetitions.isEmpty {
                // Show placeholder circles for stability criterion
                HStack(spacing: 12) {
                    ForEach(0..<stabilityCriterion, id: \.self) { _ in
                        Circle()
                            .fill(Color.clear)
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                            )
                    }
                }
            } else {
                // Show actual rep outcomes (scrollable if many)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(0..<repetitions.count, id: \.self) { index in
                            Circle()
                                .fill(repetitions[index].color)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .strokeBorder(repetitions[index].borderColor, lineWidth: repetitions[index].borderWidth)
                                )
                        }
                    }
                }
                .frame(maxWidth: 200)
            }

            // Stability progress
            if stabilityReached {
                Text("Stable! \(stabilityCriterion) clean in a row")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                    .kerning(0.3)
                    .foregroundColor(DesignTokens.Colors.accentPrimary)
            } else {
                Text("\(consecutiveClean)/\(stabilityCriterion) consecutive clean")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                    .kerning(0.3)
                    .foregroundColor(DesignTokens.Colors.textSecondary)
            }
        }
    }
}

// MARK: - Outcome Button (Small)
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

// MARK: - Outcome Button (Large)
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
