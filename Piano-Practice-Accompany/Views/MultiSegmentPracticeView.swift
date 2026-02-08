import SwiftUI

/// Practice screen for multi-segment sessions with one-tap rep flow
struct MultiSegmentPracticeView: View {
    @ObservedObject var dataManager: DataManager
    let session: PracticeSession
    let pdfURL: URL

    @State private var segments: [PracticeSegment]
    @State private var currentSegmentIndex: Int = 0
    @State private var currentTempo: Int
    @State private var repetitions: [RepetitionOutcome] = []
    @State private var consecutiveClean: Int = 0
    @State private var maxConsecutiveClean: Int = 0
    @State private var stabilityReached = false
    @State private var stabilityMessage: String? = nil
    @State private var isAutoCompleting = false
    @State private var segmentTransition = false
    @State private var showStabilityChoice = false
    @State private var dynamicCriterion: Int = 3

    // Session continuation state
    @State private var showSessionComplete = false
    @State private var showAddSegment = false
    @State private var newStartBar = ""
    @State private var newEndBar = ""
    @State private var newTempo: Int

    var onExit: () -> Void
    var onComplete: () -> Void

    init(dataManager: DataManager, session: PracticeSession, pdfURL: URL, onExit: @escaping () -> Void, onComplete: @escaping () -> Void) {
        self.dataManager = dataManager
        self.session = session
        self.pdfURL = pdfURL
        self.onExit = onExit
        self.onComplete = onComplete
        let initialTempo = session.segments.first?.tempo ?? session.tempo
        _segments = State(initialValue: session.segments)
        _currentTempo = State(initialValue: initialTempo)
        _newTempo = State(initialValue: initialTempo)
    }

    var currentSegment: PracticeSegment? {
        guard currentSegmentIndex < segments.count else { return nil }
        return segments[currentSegmentIndex]
    }

    var upcomingSegments: [PracticeSegment] {
        guard currentSegmentIndex + 1 < segments.count else { return [] }
        return Array(segments[(currentSegmentIndex + 1)...])
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                HStack(spacing: 16) {
                    Text("Segment \(currentSegmentIndex + 1) of \(segments.count)")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    if let segment = currentSegment {
                        Text(segment.barsRange)
                            .font(.custom(DesignTokens.Typography.fontMono, size: 15))
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                    }
                }

                Spacer()

                Button(action: onExit) {
                    Image(systemName: "xmark")
                        .font(.system(size: 20))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 32)
            .frame(height: 64)

            // Main practice content
            practiceContentView
                .opacity(segmentTransition ? 0 : 1)
        }
        .background(DesignTokens.Colors.bgPrimary)
        .onAppear {
            computeDynamicCriterion()
        }
    }

    // MARK: - Practice Content View
    private var practiceContentView: some View {
        HStack(spacing: 24) {
            // PDF viewer
            if let segment = currentSegment {
                MusicSheetViewer(
                    pdfURL: pdfURL,
                    highlightedBars: segment.barsRange,
                    barSelection: segment.barSelection
                )
            }

            // Control panel
            VStack(spacing: 24) {
                // Tempo section
                VStack(spacing: 12) {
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

                // Session complete prompt
                if showSessionComplete {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16))
                                .foregroundColor(DesignTokens.Colors.accentPrimary)
                            Text("All segments complete!")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .fontWeight(.medium)
                                .foregroundColor(DesignTokens.Colors.textPrimary)
                        }

                        if showAddSegment {
                            // Inline add segment form
                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Start")
                                            .font(.custom(DesignTokens.Typography.fontInterface, size: 11))
                                            .foregroundColor(DesignTokens.Colors.textMuted)
                                        TextField("Bar", text: $newStartBar)
                                            .keyboardType(.numberPad)
                                            .font(.custom(DesignTokens.Typography.fontMono, size: 14))
                                            .padding(8)
                                            .background(DesignTokens.Colors.bgSurface)
                                            .cornerRadius(DesignTokens.Radius.sm)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                            )
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("End")
                                            .font(.custom(DesignTokens.Typography.fontInterface, size: 11))
                                            .foregroundColor(DesignTokens.Colors.textMuted)
                                        TextField("Bar", text: $newEndBar)
                                            .keyboardType(.numberPad)
                                            .font(.custom(DesignTokens.Typography.fontMono, size: 14))
                                            .padding(8)
                                            .background(DesignTokens.Colors.bgSurface)
                                            .cornerRadius(DesignTokens.Radius.sm)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                            )
                                    }
                                }

                                // Tempo stepper
                                HStack(spacing: 8) {
                                    Text("Tempo")
                                        .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                                        .foregroundColor(DesignTokens.Colors.textMuted)
                                    Spacer()
                                    Button(action: { newTempo = max(20, newTempo - 5) }) {
                                        Image(systemName: "minus")
                                            .font(.system(size: 12))
                                            .foregroundColor(DesignTokens.Colors.textSecondary)
                                            .frame(width: 28, height: 28)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14)
                                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                            )
                                    }
                                    Text("\(newTempo)")
                                        .font(.custom(DesignTokens.Typography.fontMono, size: 14))
                                        .foregroundColor(DesignTokens.Colors.textPrimary)
                                        .frame(minWidth: 36)
                                    Button(action: { newTempo = min(200, newTempo + 5) }) {
                                        Image(systemName: "plus")
                                            .font(.system(size: 12))
                                            .foregroundColor(DesignTokens.Colors.textSecondary)
                                            .frame(width: 28, height: 28)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14)
                                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                            )
                                    }
                                }

                                HStack(spacing: 8) {
                                    Button(action: { appendSegment() }) {
                                        Text("Add")
                                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                            .fontWeight(.medium)
                                            .foregroundColor(DesignTokens.Colors.textInverted)
                                            .frame(maxWidth: .infinity, minHeight: 36)
                                            .background(DesignTokens.Colors.accentPrimary)
                                            .cornerRadius(DesignTokens.Radius.sm)
                                    }
                                    .buttonStyle(.plain)

                                    Button(action: { showAddSegment = false }) {
                                        Text("Cancel")
                                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                            .foregroundColor(DesignTokens.Colors.textMuted)
                                            .frame(maxWidth: .infinity, minHeight: 36)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        } else {
                            HStack(spacing: 12) {
                                Button(action: { onComplete() }) {
                                    Text("End Session")
                                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                        .fontWeight(.medium)
                                        .foregroundColor(DesignTokens.Colors.textInverted)
                                        .frame(maxWidth: .infinity, minHeight: 40)
                                        .background(DesignTokens.Colors.accentPrimary)
                                        .cornerRadius(DesignTokens.Radius.sm)
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    newTempo = currentTempo
                                    showAddSegment = true
                                }) {
                                    Text("Add Segment")
                                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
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
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(DesignTokens.Colors.bgElevated)
                    .cornerRadius(DesignTokens.Radius.sm)
                }

                // Rep buttons: Good / OK / Rough
                if !showStabilityChoice && !showSessionComplete {
                    HStack(spacing: 12) {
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

                // Upcoming segments
                if !upcomingSegments.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Upcoming")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                            .kerning(0.2)
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        VStack(spacing: 8) {
                            ForEach(upcomingSegments) { segment in
                                HStack(spacing: 8) {
                                    Text(segment.barsRange)
                                        .font(.custom(DesignTokens.Typography.fontMono, size: 13))
                                        .foregroundColor(DesignTokens.Colors.textPrimary)

                                    Text(segment.tag)
                                        .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                                        .foregroundColor(DesignTokens.Colors.textMuted)
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 40)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(DesignTokens.Colors.bgSurface)
                                .cornerRadius(DesignTokens.Radius.sm)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                Spacer()
            }
            .frame(width: 240)
        }
        .padding([.horizontal, .bottom], 32)
    }

    // MARK: - Helper Functions

    private func computeDynamicCriterion() {
        guard let segment = currentSegment else { return }
        let barProgressMap = dataManager.getBarProgress(for: session.piece.id)
        let bars = ProgressTracker.parseBarsRange(segment.barsRange)
        if let firstBar = bars.first, let progress = barProgressMap[firstBar] {
            dynamicCriterion = ProgressTracker.stabilityCriterion(for: progress)
        } else {
            dynamicCriterion = 5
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
        completeCurrentSegment(outcome: "Clean", maxClean: maxConsecutiveClean, crit: dynamicCriterion)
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
        completeCurrentSegment(outcome: outcome, maxClean: maxConsecutiveClean, crit: dynamicCriterion)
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

        completeCurrentSegment(outcome: outcome, maxClean: maxConsecutiveClean, crit: dynamicCriterion)
    }

    private func completeCurrentSegment(outcome: String, maxClean: Int? = nil, crit: Int? = nil) {
        guard let segment = currentSegment else { return }

        // Save data for current segment
        let logEntry = PracticeLogEntry(
            pieceId: session.piece.id,
            date: Date(),
            barsRange: segment.barsRange,
            tempo: currentTempo,
            outcome: outcome
        )
        dataManager.addPracticeLog(logEntry)

        let practicedBars = ProgressTracker.parseBarsRange(segment.barsRange)
        var currentBarProgress = dataManager.getBarProgress(for: session.piece.id)

        for barNum in practicedBars {
            if let existingBar = currentBarProgress[barNum] {
                currentBarProgress[barNum] = ProgressTracker.updateBarProgress(
                    bar: existingBar,
                    outcome: outcome,
                    tempo: currentTempo,
                    maxConsecutiveClean: maxClean,
                    criterion: crit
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
                    maxConsecutiveClean: maxClean,
                    criterion: crit
                )
            }
        }

        dataManager.updateBarProgress(for: session.piece.id, bars: currentBarProgress)

        // Advance to next segment or show completion prompt
        if currentSegmentIndex < segments.count - 1 {
            // Transition animation
            withAnimation(.easeInOut(duration: 0.3)) {
                segmentTransition = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                // Reset rep state
                repetitions = []
                consecutiveClean = 0
                maxConsecutiveClean = 0
                stabilityReached = false
                stabilityMessage = nil
                isAutoCompleting = false
                showStabilityChoice = false

                currentSegmentIndex += 1
                if let nextSegment = currentSegment {
                    currentTempo = nextSegment.tempo
                }

                // Compute criterion for new segment
                computeDynamicCriterion()

                withAnimation(.easeInOut(duration: 0.3)) {
                    segmentTransition = false
                }
            }
        } else {
            // Show session complete prompt instead of ending immediately
            showSessionComplete = true
        }
    }

    private func appendSegment() {
        guard let start = Int(newStartBar.trimmingCharacters(in: .whitespaces)),
              let end = Int(newEndBar.trimmingCharacters(in: .whitespaces)),
              start > 0, end >= start else { return }

        let newSegment = PracticeSegment(
            barsRange: "Bars \(start)–\(end)",
            tempo: newTempo,
            tag: "Added"
        )
        segments.append(newSegment)
        showSessionComplete = false
        showAddSegment = false
        newStartBar = ""
        newEndBar = ""

        // Transition to the new segment
        withAnimation(.easeInOut(duration: 0.3)) {
            segmentTransition = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            repetitions = []
            consecutiveClean = 0
            maxConsecutiveClean = 0
            stabilityReached = false
            stabilityMessage = nil
            isAutoCompleting = false
            showStabilityChoice = false

            currentSegmentIndex = segments.count - 1
            currentTempo = newTempo

            computeDynamicCriterion()

            withAnimation(.easeInOut(duration: 0.3)) {
                segmentTransition = false
            }
        }
    }
}

#Preview {
    if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
        MultiSegmentPracticeView(
            dataManager: DataManager.shared,
            session: .mock,
            pdfURL: pdfURL,
            onExit: { print("Exit") },
            onComplete: { print("Complete") }
        )
        .frame(width: 1024, height: 768)
    }
}
