import SwiftUI

/// Design tokens matching the Pencil design system
struct DesignTokens {
    // MARK: - Colors
    struct Colors {
        // Text colors
        static let textPrimary = Color(hex: "#3A3835")
        static let textSecondary = Color(hex: "#6B6560")
        static let textMuted = Color(hex: "#9B9490")
        static let textInverted = Color(hex: "#FAF8F5")

        // Background colors
        static let bgPrimary = Color(hex: "#FAF8F5")
        static let bgSurface = Color(hex: "#F5F3F0")
        static let bgMuted = Color(hex: "#F0F0F0")
        static let bgElevated = Color.white

        // Accent colors
        static let accentPrimary = Color(hex: "#2C3E3B")
        static let accentHover = Color(hex: "#243330")
        static let accentSuccess = Color.black
        static let accentFail = Color(hex: "#999999")
        static let accentMixed = Color(hex: "#666666")

        // Border colors
        static let borderDefault = Color(hex: "#DDD9D3")
        static let borderSubtle = Color(hex: "#E8E5E0")

        // Highlight
        static let highlightSoft = Color(hex: "#2C3E3B").opacity(0.08)

        // Shadow
        static let shadowSubtle = Color.black.opacity(0.03)
    }

    // MARK: - Spacing
    struct Spacing {
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 20
        static let lg: CGFloat = 32
        static let xl: CGFloat = 48
        static let xxl: CGFloat = 64
        static let xxxl: CGFloat = 96
    }

    // MARK: - Corner Radius
    struct Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 10
        static let lg: CGFloat = 16
    }

    // MARK: - Typography
    struct Typography {
        static let fontPrimary = "Georgia"
        static let fontMono = "Menlo"
        static let fontInterface = "Inter"
    }
}

// MARK: - Color Extension for Hex Support
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
