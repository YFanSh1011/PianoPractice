import SwiftUI

/// The full app icon: paper radial-gradient squircle with a hairline
/// staff, a small indigo accent dot, and the quarter-note glyph.
/// Geometry matches the "paper" icon spec in Icon & Launch v3:
///
/// - squircle with 22% corner radius
/// - radial paper gradient from white centre to cool grey
/// - inset hairline stroke
/// - glyph at ~58% of the canvas, centred
/// - hairline staff at 58% of height, inset 12% from each side
/// - 7% dot at the bottom-right corner (accent colour)
///
/// Use size 1024 for PNG export; the view scales proportionally to
/// whatever frame you give it.
struct AppIconView: View {
    enum Variant {
        case paper   // default light icon
        case dark    // dark-mode variant
        case tinted  // iOS 18 tinted (system tints it — we render a monochrome grayscale)
    }

    var variant: Variant = .paper

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cornerRadius = side * 0.22
            ZStack {
                background
                staff(in: side)
                QuarterNoteGlyph(flatInk: true, tint: glyphColor)
                    .frame(width: side * 0.58, height: side * 0.58)
                dot(in: side)
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.ppInk.opacity(innerRingAlpha), lineWidth: 1)
            )
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: - Style per variant

    @ViewBuilder
    private var background: some View {
        switch variant {
        case .paper:
            RadialGradient(
                colors: [
                    Color(ppHex: 0xFFFFFF),
                    Color(ppHex: 0xF4F5F7),
                    Color(ppHex: 0xE6E8EE)
                ],
                center: UnitPoint(x: 0.3, y: 0.1),
                startRadius: 0,
                endRadius: 600
            )
        case .dark:
            RadialGradient(
                colors: [
                    Color(ppHex: 0x1C1F26),
                    Color(ppHex: 0x14161C),
                    Color(ppHex: 0x0B0C10)
                ],
                center: UnitPoint(x: 0.3, y: 0.1),
                startRadius: 0,
                endRadius: 600
            )
        case .tinted:
            // iOS 18 tinted mode composites over whatever tint the user
            // picks. Render a medium-grey so the tint reads cleanly.
            Color(ppHex: 0x8A8A90)
        }
    }

    private var glyphColor: Color {
        switch variant {
        case .paper:  return .ppInk
        case .dark:   return Color(ppHex: 0xE9EBF0)
        case .tinted: return Color.white
        }
    }

    private var innerRingAlpha: Double {
        switch variant {
        case .paper:  return 0.06
        case .dark:   return 0.12
        case .tinted: return 0.0
        }
    }

    // MARK: - Elements

    private func staff(in side: CGFloat) -> some View {
        Rectangle()
            .fill(Color.ppInk.opacity(variant == .dark ? 0.22 : 0.12))
            .frame(height: max(1, side * 0.004))
            .padding(.horizontal, side * 0.12)
            .offset(y: side * 0.08)
    }

    private func dot(in side: CGFloat) -> some View {
        let dotSize = side * 0.07
        let dotColor: Color = variant == .tinted ? .white : .ppAccent
        return Circle()
            .fill(dotColor)
            .frame(width: dotSize, height: dotSize)
            .overlay(
                Circle()
                    .strokeBorder(dotColor.opacity(0.14), lineWidth: dotSize * 0.6)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(side * 0.14)
    }
}

#Preview("paper · 256") {
    AppIconView(variant: .paper)
        .frame(width: 256, height: 256)
        .padding(30)
        .background(Color.ppBg)
}

#Preview("paper ladder") {
    HStack(alignment: .bottom, spacing: 18) {
        ForEach([180, 120, 80, 40], id: \.self) { s in
            VStack(spacing: 6) {
                AppIconView(variant: .paper)
                    .frame(width: CGFloat(s), height: CGFloat(s))
                Text("\(s)")
                    .font(PPFont.mono(10))
                    .foregroundStyle(Color.ppTert)
            }
        }
    }
    .padding(30)
    .background(Color.ppPaper)
}

#Preview("dark") {
    AppIconView(variant: .dark)
        .frame(width: 256, height: 256)
        .padding(30)
        .background(Color.black)
}

#Preview("tinted") {
    AppIconView(variant: .tinted)
        .frame(width: 256, height: 256)
        .padding(30)
        .background(Color.black)
}
