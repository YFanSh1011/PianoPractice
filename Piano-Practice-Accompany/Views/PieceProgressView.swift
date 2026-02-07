import SwiftUI

/// Progress tracking screen showing piece statistics and practice log
struct PieceProgressView: View {
    let piece: MusicPiece
    let progress: PieceProgress
    let logEntries: [PracticeLogEntry]

    var onBack: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            // Left content - piece info and progress stats
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                // Piece title
                Text(piece.fullTitle)
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 32))
                    .kerning(0.5)
                    .lineSpacing(1.4 * 32 - 32)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                // Progress summary
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                    Text(progress.summaryText)
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    // Progress states row
                    HStack(spacing: DesignTokens.Spacing.xl) {
                        ProgressStateView(count: progress.newBars, state: .new)
                        ProgressStateView(count: progress.learningBars, state: .learning)
                        ProgressStateView(count: progress.stableBars, state: .stable)
                        ProgressStateView(count: progress.masteredBars, state: .mastered)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // Right content - practice log
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                // Log section
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                    Text("Recent")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    VStack(spacing: DesignTokens.Spacing.lg) {
                        ForEach(Array(logEntries.enumerated()), id: \.offset) { index, entry in
                            LogEntryView(entry: entry)

                            if index < logEntries.count - 1 {
                                Rectangle()
                                    .fill(DesignTokens.Colors.borderSubtle)
                                    .frame(height: 1)
                            }
                        }
                    }
                }
                .frame(width: 200)

                Spacer()

                // Back link
                Button(action: onBack) {
                    Text("Back")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .frame(width: 200, height: 40)
                }
                .buttonStyle(.plain)
            }
            .frame(maxHeight: .infinity)
            .frame(width: 280)
        }
        .padding(DesignTokens.Spacing.xxxl)
        .background(DesignTokens.Colors.bgPrimary)
    }
}

/// Individual progress state display
struct ProgressStateView: View {
    let count: Int
    let state: ProgressState

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            Text("\(count)")
                .font(.custom(DesignTokens.Typography.fontInterface, size: 24))
                .fontWeight(.medium)
                .foregroundColor(DesignTokens.Colors.textPrimary)

            Text(state.rawValue)
                .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                .kerning(0.2)
                .foregroundColor(DesignTokens.Colors.textMuted)
        }
    }
}

/// Individual log entry display
struct LogEntryView: View {
    let entry: PracticeLogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.dateText)
                .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                .kerning(0.2)
                .foregroundColor(DesignTokens.Colors.textMuted)

            Text(entry.detailText)
                .font(.custom(DesignTokens.Typography.fontMono, size: 13))
                .kerning(0.3)
                .foregroundColor(DesignTokens.Colors.textPrimary)

            Text(entry.outcome)
                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                .kerning(0.2)
                .foregroundColor(DesignTokens.Colors.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    PieceProgressView(
        piece: .chopinNocturne,
        progress: .chopinProgress,
        logEntries: PracticeLogEntry.mockEntries,
        onBack: {
            print("Back tapped")
        }
    )
    .frame(width: 1024, height: 768)
}
