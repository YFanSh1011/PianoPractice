import SwiftUI

/// Main practice launch screen matching the Pencil design
struct PracticeLaunchView: View {
    let session: PracticeSession
    var onStartPractice: () -> Void = {}
    var onChangePiece: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            // Status bar
            StatusBar()

            // Main content
            HStack(spacing: 0) {
                // Left content - piece information
                PieceInformationView(session: session)

                // Right content - actions
                VStack(spacing: DesignTokens.Spacing.md) {
                    // Start button
                    Button(action: onStartPractice) {
                        Text("Start Practice")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 17))
                            .fontWeight(.medium)
                            .kerning(0.3)
                            .foregroundColor(DesignTokens.Colors.textInverted)
                            .frame(width: 200, height: 56)
                            .background(DesignTokens.Colors.accentPrimary)
                            .cornerRadius(DesignTokens.Radius.md)
                    }

                    // Change piece link
                    Button(action: onChangePiece) {
                        Text("Change piece")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .kerning(0.2)
                            .foregroundColor(DesignTokens.Colors.textMuted)
                            .frame(width: 200, height: 40)
                    }
                }
                .frame(maxHeight: .infinity)
                .frame(width: 280)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(DesignTokens.Spacing.xxxl)
        }
        .background(DesignTokens.Colors.bgPrimary)
    }
}

#Preview {
    PracticeLaunchView(
        session: .mock,
        onStartPractice: {
            print("Start practice tapped")
        },
        onChangePiece: {
            print("Change piece tapped")
        }
    )
    .frame(width: 1024, height: 768)
}
