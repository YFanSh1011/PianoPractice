import SwiftUI

/// Layered shadows matching the hi-fi (§1.3). Each modifier stacks two
/// shadows to get a soft + lift look that matches CSS dual shadows.
extension View {
    func ppShadowSm() -> some View {
        self.shadow(color: .black.opacity(0.04), radius: 0, y: 1)
            .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
    }

    func ppShadowMd() -> some View {
        self.shadow(color: .black.opacity(0.05), radius: 6, y: 2)
            .shadow(color: .black.opacity(0.08), radius: 28, y: 12)
    }

    func ppShadowLg() -> some View {
        self.shadow(color: .black.opacity(0.06), radius: 12, y: 4)
            .shadow(color: .black.opacity(0.12), radius: 60, y: 30)
    }
}
