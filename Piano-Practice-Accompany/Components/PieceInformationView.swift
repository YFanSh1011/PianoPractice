import SwiftUI

/// Displays practice session piece information
struct PieceInformationView: View {
    let session: PracticeSession

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
            // Piece title and details
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                Text(session.piece.fullTitle)
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 32))
                    .kerning(0.5)
                    .lineSpacing(1.4 * 32 - 32)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    Text(session.barsRange)
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 22))
                        .kerning(0.3)
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    Text("\(session.tempo) BPM")
                        .font(.custom(DesignTokens.Typography.fontMono, size: 20))
                        .fontWeight(.light)
                        .kerning(0.5)
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    Text(session.reason)
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 17))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }
            }

            // Session info row
            HStack(spacing: DesignTokens.Spacing.lg) {
                Text(session.estimatedDuration)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                    .kerning(0.2)
                    .foregroundColor(DesignTokens.Colors.textMuted)

                Text("\(session.segmentCount) segments")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                    .kerning(0.2)
                    .foregroundColor(DesignTokens.Colors.textMuted)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

#Preview {
    PieceInformationView(session: .mock)
        .padding(DesignTokens.Spacing.xxxl)
        .background(DesignTokens.Colors.bgPrimary)
}
