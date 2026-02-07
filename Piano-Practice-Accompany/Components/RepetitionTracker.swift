import SwiftUI

/// Outcome for each repetition
enum RepetitionOutcome {
    case notStarted
    case clean
    case mixed
    case fail
    case current

    var color: Color {
        switch self {
        case .notStarted:
            return Color.clear
        case .clean:
            return DesignTokens.Colors.accentPrimary
        case .mixed:
            return DesignTokens.Colors.textSecondary
        case .fail:
            return DesignTokens.Colors.accentFail
        case .current:
            return Color.clear
        }
    }

    var borderColor: Color {
        switch self {
        case .notStarted:
            return DesignTokens.Colors.borderDefault
        case .current:
            return DesignTokens.Colors.accentPrimary
        default:
            return Color.clear
        }
    }

    var borderWidth: CGFloat {
        switch self {
        case .notStarted:
            return 1
        case .current:
            return 2
        default:
            return 0
        }
    }
}

/// Repetition tracker component
struct RepetitionTracker: View {
    let repetitions: [RepetitionOutcome]
    let total: Int

    var completedCount: Int {
        repetitions.filter { $0 == .clean || $0 == .mixed || $0 == .fail }.count
    }

    var body: some View {
        VStack(alignment: .center, spacing: 16) {
            // Label
            Text("REPETITIONS")
                .font(.custom(DesignTokens.Typography.fontInterface, size: 11))
                .fontWeight(.medium)
                .kerning(1.5)
                .foregroundColor(DesignTokens.Colors.textMuted)

            // Circles
            HStack(spacing: 12) {
                ForEach(0..<total, id: \.self) { index in
                    Circle()
                        .fill(index < repetitions.count ? repetitions[index].color : Color.clear)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    index < repetitions.count ? repetitions[index].borderColor : DesignTokens.Colors.borderDefault,
                                    lineWidth: index < repetitions.count ? repetitions[index].borderWidth : 1
                                )
                        )
                }
            }

            // Progress text
            Text("\(completedCount) of \(total) complete")
                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                .kerning(0.3)
                .foregroundColor(DesignTokens.Colors.textSecondary)
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        RepetitionTracker(
            repetitions: [.clean, .mixed, .clean, .current],
            total: 6
        )

        RepetitionTracker(
            repetitions: [],
            total: 6
        )

        RepetitionTracker(
            repetitions: [.clean, .clean, .clean, .clean, .clean, .clean],
            total: 6
        )
    }
    .padding()
    .background(DesignTokens.Colors.bgPrimary)
}
