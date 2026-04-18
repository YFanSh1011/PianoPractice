import SwiftUI

/// Hi-fi design token colors. Pre-converted from OKLCH in the mockup to
/// sRGB hex, since SwiftUI can't parse `oklch()` directly. See
/// `piano-practice-app/project/README.md` §1.1 for the source of truth.
extension Color {
    // MARK: - Neutrals (cool off-white paper + near-black ink)

    static let ppBg          = Color(ppHex: 0xF4F5F7)  // app background
    static let ppPaper       = Color(ppHex: 0xFBFBFC)  // card surface
    static let ppPaper2      = Color(ppHex: 0xEEF0F3)  // inset / field bg
    static let ppLine        = Color(ppHex: 0xE1E4EA)  // hairline
    static let ppLineStrong  = Color(ppHex: 0xC9CDD6)  // emphasised divider
    static let ppInk         = Color(ppHex: 0x101217)  // primary text / primary button bg
    static let ppInk2        = Color(ppHex: 0x2A2E38)  // secondary text
    static let ppMuted       = Color(ppHex: 0x636A76)  // tertiary text / labels
    static let ppTert        = Color(ppHex: 0x8A92A0)  // disabled / very muted

    // MARK: - Indigo accent (CTA + active state)

    static let ppAccent      = Color(ppHex: 0x3D5AB8)
    static let ppAccent2     = Color(ppHex: 0x7187CE)
    static let ppAccentWash  = Color(ppHex: 0xEEF0FB)
    static let ppAccentLine  = Color(ppHex: 0xC7D0EF)

    // MARK: - Four module hues (same chroma, varied hue)

    static let ppGuided      = Color(ppHex: 0x5A6FC7)  // indigo
    static let ppSeg         = Color(ppHex: 0xB78338)  // amber
    static let ppFree        = Color(ppHex: 0x2E9A84)  // teal
    static let ppRun         = Color(ppHex: 0xA04890)  // magenta

    static let ppGuidedWash  = Color(ppHex: 0xEDEFF9)
    static let ppSegWash     = Color(ppHex: 0xFAF3E8)
    static let ppFreeWash    = Color(ppHex: 0xE8F4F0)
    static let ppRunWash     = Color(ppHex: 0xF7EAF2)

    // MARK: - Status (attempt outcomes)

    static let ppClean       = Color(ppHex: 0x2F9667)  // clean / solid
    static let ppRough       = Color(ppHex: 0xC7522B)  // rough / destructive
    static let ppMixed       = Color(ppHex: 0xBF9534)  // mixed

    // MARK: - Dark palette (drill + run-through)

    static let ppDarkBg      = Color(ppHex: 0x0D0E12)
    static let ppDarkBg2     = Color(ppHex: 0x0A0B0E)
    static let ppDarkLine    = Color.white.opacity(0.08)
    static let ppDarkText    = Color(ppHex: 0xE9EBF0)
    static let ppDarkText2   = Color.white.opacity(0.55)
}

extension Color {
    /// Hex initialiser — distinct name from any Apple API that might collide.
    init(ppHex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((ppHex >> 16) & 0xFF) / 255,
            green: Double((ppHex >> 8)  & 0xFF) / 255,
            blue:  Double( ppHex        & 0xFF) / 255,
            opacity: alpha
        )
    }
}

extension ModuleKind {
    /// The module's representative hue — drives timeline bands, pill fills,
    /// and segment-overlay color on the score.
    var ppColor: Color {
        switch self {
        case .guidedPractice: return .ppGuided
        case .segmentation:   return .ppSeg
        case .freePractice:   return .ppFree
        case .runThrough:     return .ppRun
        }
    }

    var ppWash: Color {
        switch self {
        case .guidedPractice: return .ppGuidedWash
        case .segmentation:   return .ppSegWash
        case .freePractice:   return .ppFreeWash
        case .runThrough:     return .ppRunWash
        }
    }

    /// UIKit counterpart, for CoreGraphics drawing inside PDFPage.draw.
    var ppUIColor: UIColor {
        UIColor(ppColor)
    }
}
