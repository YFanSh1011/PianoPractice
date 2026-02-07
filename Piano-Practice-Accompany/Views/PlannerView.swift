import SwiftUI

/// Session planner screen where users choose duration and start practicing
struct PlannerView: View {
    let session: PracticeSession
    @State private var selectedDuration: Int = 30

    var onStartSession: (Int) -> Void = { _ in }
    var onBack: () -> Void = {}

    let durationOptions = [20, 30, 45]

    var body: some View {
        HStack(spacing: 0) {
            // Left content - piece info and segments
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                // Piece title
                Text(session.piece.fullTitle)
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 32))
                    .kerning(0.5)
                    .lineSpacing(1.4 * 32 - 32)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                // Segments list
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                    Text("Your session")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.5)
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    VStack(spacing: DesignTokens.Spacing.lg) {
                        ForEach(Array(session.segments.enumerated()), id: \.offset) { index, segment in
                            SegmentRowView(segment: segment)

                            if index < session.segments.count - 1 {
                                Rectangle()
                                    .fill(DesignTokens.Colors.borderSubtle)
                                    .frame(height: 1)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // Right content - duration selector and actions
            VStack(spacing: DesignTokens.Spacing.md) {
                // Duration selector
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    Text("How long?")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    HStack(spacing: DesignTokens.Spacing.sm) {
                        ForEach(durationOptions, id: \.self) { duration in
                            Button(action: {
                                selectedDuration = duration
                            }) {
                                Text("\(duration)")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                                    .fontWeight(selectedDuration == duration ? .medium : .regular)
                                    .foregroundColor(
                                        selectedDuration == duration
                                        ? DesignTokens.Colors.textInverted
                                        : DesignTokens.Colors.textPrimary
                                    )
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(
                                        selectedDuration == duration
                                        ? DesignTokens.Colors.accentPrimary
                                        : Color.clear
                                    )
                                    .cornerRadius(DesignTokens.Radius.md)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                            .strokeBorder(
                                                selectedDuration == duration
                                                ? Color.clear
                                                : DesignTokens.Colors.borderDefault,
                                                lineWidth: 1
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("minutes")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }
                .frame(width: 200)

                // Start button
                Button(action: {
                    onStartSession(selectedDuration)
                }) {
                    Text("Start Session")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 17))
                        .fontWeight(.medium)
                        .kerning(0.3)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(width: 200, height: 56)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)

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

#Preview {
    PlannerView(
        session: .mock,
        onStartSession: { duration in
            print("Start session with \(duration) minutes")
        },
        onBack: {
            print("Back tapped")
        }
    )
    .frame(width: 1024, height: 768)
}
