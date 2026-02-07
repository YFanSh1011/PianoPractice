import SwiftUI

/// Post-practice summary screen showing session results
struct PracticeSummaryView: View {
    let session: PracticeSession
    let outcome: String
    let repetitionsCompleted: Int
    let tempo: Int

    var onViewProgress: () -> Void
    var onDone: () -> Void

    var outcomeColor: Color {
        switch outcome {
        case "Clean":
            return DesignTokens.Colors.accentPrimary
        case "Mixed":
            return DesignTokens.Colors.textSecondary
        case "Fail":
            return DesignTokens.Colors.textMuted
        default:
            return DesignTokens.Colors.textSecondary
        }
    }

    var body: some View {
        HStack(spacing: 48) {
            // Left Panel - Summary info
            VStack(spacing: 32) {
                Spacer()

                // Success icon
                ZStack {
                    Circle()
                        .fill(DesignTokens.Colors.accentPrimary)
                        .frame(width: 96, height: 96)

                    Image(systemName: "checkmark")
                        .font(.system(size: 48, weight: .light))
                        .foregroundColor(DesignTokens.Colors.textInverted)
                }

                // Title
                Text("Session Complete")
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 32))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                // Piece info
                Text(session.piece.fullTitle)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                // Stats section
                VStack(spacing: 16) {
                    // Practiced
                    HStack(spacing: 12) {
                        Text("Practiced:")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text("\(session.barsRange) @ \(tempo) BPM")
                            .font(.custom(DesignTokens.Typography.fontMono, size: 15))
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                    }

                    // Repetitions
                    HStack(spacing: 12) {
                        Text("Repetitions:")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text("\(repetitionsCompleted) completed")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                    }

                    // Overall outcome
                    HStack(spacing: 12) {
                        Text("Overall:")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text(outcome)
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .fontWeight(.medium)
                            .foregroundColor(outcomeColor)
                    }
                }

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)

            // Right Panel - Actions
            VStack(spacing: 24) {
                // View Progress button
                Button(action: onViewProgress) {
                    Text("View Progress")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 17))
                        .fontWeight(.medium)
                        .kerning(0.3)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(width: 200, height: 56)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)

                // Done button
                Button(action: onDone) {
                    Text("Done")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .frame(width: 200, height: 44)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .frame(maxHeight: .infinity)
            .frame(width: 280)
        }
        .padding(DesignTokens.Spacing.xxxl)
        .background(DesignTokens.Colors.bgPrimary)
    }
}

#Preview {
    PracticeSummaryView(
        session: .mock,
        outcome: "Clean",
        repetitionsCompleted: 6,
        tempo: 72,
        onViewProgress: {
            print("View Progress")
        },
        onDone: {
            print("Done")
        }
    )
    .frame(width: 1024, height: 768)
}
