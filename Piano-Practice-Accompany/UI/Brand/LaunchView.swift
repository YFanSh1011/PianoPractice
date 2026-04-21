import SwiftUI

/// The app's launch screen — a borderless, icon-only treatment that
/// matches the design spec in Icon & Launch v3:
///
/// - Background is `Color.ppBg` (matches the app itself, so handoff feels
///   continuous rather than swapping).
/// - Raw quarter-note glyph (no container chrome) centred on the screen,
///   sized at roughly 8–10% of the shortest side.
/// - **Breath** animation: scale 0.96 → 1.0 with an opacity fade, 700ms
///   easeOut. Respects `accessibilityReduceMotion` — opacity still fades,
///   scale is skipped.
/// - Hand-off to the main app fires at 700ms with a 150ms cross-dissolve.
struct LaunchView<Content: View>: View {
    @ViewBuilder var content: () -> Content

    @State private var appeared = false
    @State private var handedOff = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if handedOff {
                content()
                    .transition(.opacity)
            } else {
                launchLayer
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: handedOff)
    }

    private var launchLayer: some View {
        ZStack {
            Color.ppBg.ignoresSafeArea()
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let glyphHeight = side * 0.12
                QuarterNoteGlyph(flatInk: true)
                    .frame(height: glyphHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .scaleEffect(reduceMotion ? 1.0 : (appeared ? 1.0 : 0.96))
                    .opacity(appeared ? 1 : 0)
                    .animation(.easeOut(duration: 0.7), value: appeared)
            }
        }
        .onAppear {
            appeared = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                handedOff = true
            }
        }
    }
}

#Preview("launch") {
    LaunchView {
        Text("Library would load here")
            .font(PPFont.display(28))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.ppPaper)
    }
}
