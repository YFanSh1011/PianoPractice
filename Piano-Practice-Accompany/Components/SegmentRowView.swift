import SwiftUI

/// Individual segment row in the planner
struct SegmentRowView: View {
    let segment: PracticeSegment

    var body: some View {
        HStack(alignment: .center, spacing: DesignTokens.Spacing.lg) {
            Text(segment.barsRange)
                .font(.custom(DesignTokens.Typography.fontPrimary, size: 20))
                .kerning(0.3)
                .foregroundColor(DesignTokens.Colors.textPrimary)

            Text("\(segment.tempo) BPM")
                .font(.custom(DesignTokens.Typography.fontMono, size: 16))
                .fontWeight(.light)
                .kerning(0.5)
                .foregroundColor(DesignTokens.Colors.textSecondary)

            Text(segment.tag)
                .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                .kerning(0.2)
                .foregroundColor(DesignTokens.Colors.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    VStack(spacing: 0) {
        SegmentRowView(segment: .chopinSegment1)

        Rectangle()
            .fill(DesignTokens.Colors.borderSubtle)
            .frame(height: 1)

        SegmentRowView(segment: .chopinSegment2)

        Rectangle()
            .fill(DesignTokens.Colors.borderSubtle)
            .frame(height: 1)

        SegmentRowView(segment: .chopinSegment3)
    }
    .padding()
    .background(DesignTokens.Colors.bgPrimary)
}
