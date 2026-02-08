import SwiftUI

/// Practice screen for multi-segment sessions
struct MultiSegmentPracticeView: View {
    @ObservedObject var dataManager: DataManager
    let session: PracticeSession
    let pdfURL: URL

    @State private var currentSegmentIndex: Int = 0
    @State private var currentTempo: Int
    @State private var showingOutcomePrompt = false
    @State private var stabilityMessage: String? = nil

    var onExit: () -> Void
    var onComplete: () -> Void

    init(dataManager: DataManager, session: PracticeSession, pdfURL: URL, onExit: @escaping () -> Void, onComplete: @escaping () -> Void) {
        self.dataManager = dataManager
        self.session = session
        self.pdfURL = pdfURL
        self.onExit = onExit
        self.onComplete = onComplete
        _currentTempo = State(initialValue: session.segments.first?.tempo ?? session.tempo)
    }

    var currentSegment: PracticeSegment? {
        guard currentSegmentIndex < session.segments.count else { return nil }
        return session.segments[currentSegmentIndex]
    }

    var upcomingSegments: [PracticeSegment] {
        guard currentSegmentIndex + 1 < session.segments.count else { return [] }
        return Array(session.segments[(currentSegmentIndex + 1)...])
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                // Segment progress
                HStack(spacing: 16) {
                    Text("Segment \(currentSegmentIndex + 1) of \(session.segments.count)")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    if let segment = currentSegment {
                        Text(segment.barsRange)
                            .font(.custom(DesignTokens.Typography.fontMono, size: 15))
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                    }
                }

                Spacer()

                // Exit button
                Button(action: onExit) {
                    Image(systemName: "xmark")
                        .font(.system(size: 20))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 32)
            .frame(height: 64)

            if showingOutcomePrompt {
                // Outcome selection screen
                outcomePromptView
            } else {
                // Main practice content
                practiceContentView
            }
        }
        .background(DesignTokens.Colors.bgPrimary)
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
            VStack(spacing: 32) {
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

                // Complete segment button
                Button(action: {
                    showingOutcomePrompt = true
                }) {
                    Text("Complete Segment")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(width: 200, height: 56)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)
            }
            .frame(width: 240)
        }
        .padding([.horizontal, .bottom], 32)
    }

    // MARK: - Outcome Prompt View
    private var outcomePromptView: some View {
        ZStack(alignment: .bottom) {
            // Large PDF viewer
            if let segment = currentSegment {
                MusicSheetViewer(
                    pdfURL: pdfURL,
                    highlightedBars: segment.barsRange,
                    barSelection: segment.barSelection
                )
                .padding(.init(top: 40, leading: 80, bottom: 160, trailing: 80))
            }

            // Bottom prompt
            VStack(spacing: 16) {
                Text("How was this segment?")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                HStack(spacing: 64) {
                    OutcomeButtonLarge(type: .clean) {
                        handleSegmentOutcome("Clean")
                    }
                    OutcomeButtonLarge(type: .mixed) {
                        handleSegmentOutcome("Mixed")
                    }
                    OutcomeButtonLarge(type: .fail) {
                        handleSegmentOutcome("Fail")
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

    private func handleSegmentOutcome(_ outcome: String) {
        guard let segment = currentSegment else { return }

        // Create practice log entry with actual outcome
        let logEntry = PracticeLogEntry(
            pieceId: session.piece.id,
            date: Date(),
            barsRange: segment.barsRange,
            tempo: currentTempo,
            outcome: outcome
        )
        dataManager.addPracticeLog(logEntry)

        // Update bar progress for each bar in the segment
        let practicedBars = ProgressTracker.parseBarsRange(segment.barsRange)
        var currentBarProgress = dataManager.getBarProgress(for: session.piece.id)

        for barNum in practicedBars {
            if let existingBar = currentBarProgress[barNum] {
                currentBarProgress[barNum] = ProgressTracker.updateBarProgress(
                    bar: existingBar,
                    outcome: outcome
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
                    outcome: outcome
                )
            }
        }

        dataManager.updateBarProgress(for: session.piece.id, bars: currentBarProgress)

        // Check if bars reached stability for "good enough" signal
        if outcome == "Clean" {
            let allStable = practicedBars.allSatisfy { barNum in
                if let bar = currentBarProgress[barNum] {
                    return bar.state == .stable || bar.state == .mastered
                }
                return false
            }
            if allStable {
                stabilityMessage = "These bars are stable. Revisit in a few days for best retention."
            }
        }

        showingOutcomePrompt = false

        // Move to next segment or complete session
        if currentSegmentIndex < session.segments.count - 1 {
            currentSegmentIndex += 1
            if let nextSegment = currentSegment {
                currentTempo = nextSegment.tempo
            }
        } else {
            onComplete()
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
