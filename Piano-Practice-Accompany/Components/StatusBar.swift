import SwiftUI

/// Status bar component matching the design
struct StatusBar: View {
    var body: some View {
        HStack(spacing: 0) {
            // Left status
            HStack(spacing: 16) {
                Text(currentTime)
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 13))
                    .kerning(0.3)
                    .foregroundColor(DesignTokens.Colors.textMuted)
            }

            Spacer()

            // Right status
            HStack(spacing: 12) {
                Image(systemName: "wifi")
                    .font(.system(size: 14))
                    .foregroundColor(DesignTokens.Colors.textMuted)

                Text("100%")
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 13))
                    .kerning(0.3)
                    .foregroundColor(DesignTokens.Colors.textMuted)
            }
        }
        .frame(height: 32)
        .padding(.horizontal, 32)
        .padding(.vertical, 8)
    }

    private var currentTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: Date())
    }
}

#Preview {
    StatusBar()
        .background(DesignTokens.Colors.bgPrimary)
}
