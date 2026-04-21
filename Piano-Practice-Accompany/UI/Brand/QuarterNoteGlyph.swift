import SwiftUI

/// The brand quarter-note glyph, rendered via Canvas. Geometry matches
/// the SVG in the Icon & Launch v3 design (viewBox 100×130):
///
/// - Stem: rounded rect at (55, 10) size (6, 90), corner radius 2.5
/// - Flag: cubic path over the top of the stem (opacity 0.92)
/// - Notehead: rotated ellipse at (50, 100), radii (22, 14), rotated -22°
///
/// Renders in a linear ink gradient by default (ppInk2 → ppInk) for a
/// subtle letterpress feel. `flatInk` paints solid ink (crisper at small
/// sizes). `tint` overrides the colour entirely — used for dark / tinted
/// app-icon variants.
struct QuarterNoteGlyph: View {
    var flatInk: Bool = false
    var tint: Color?

    var body: some View {
        Canvas { ctx, size in
            // Map the 100×130 viewBox to the actual size, preserving aspect.
            let scale = min(size.width / 100.0, size.height / 130.0)
            let offsetX = (size.width - 100.0 * scale) / 2.0
            let offsetY = (size.height - 130.0 * scale) / 2.0
            ctx.translateBy(x: offsetX, y: offsetY)
            ctx.scaleBy(x: scale, y: scale)

            let inkShading = shading(in: ctx)

            // Stem
            let stem = Path(roundedRect:
                CGRect(x: 55, y: 10, width: 6, height: 90),
                cornerRadius: 2.5
            )
            ctx.fill(stem, with: inkShading)

            // Flag (opacity 0.92)
            var flag = Path()
            flag.move(to: CGPoint(x: 61, y: 10))
            flag.addCurve(
                to: CGPoint(x: 78, y: 50),
                control1: CGPoint(x: 78, y: 18),
                control2: CGPoint(x: 86, y: 32)
            )
            flag.addCurve(
                to: CGPoint(x: 66, y: 38),
                control1: CGPoint(x: 76, y: 44),
                control2: CGPoint(x: 72, y: 40)
            )
            flag.addLine(to: CGPoint(x: 66, y: 22))
            flag.closeSubpath()
            ctx.opacity = 0.92
            ctx.fill(flag, with: inkShading)
            ctx.opacity = 1.0

            // Notehead — tilt around (50, 100)
            ctx.drawLayer { layer in
                layer.translateBy(x: 50, y: 100)
                layer.rotate(by: .degrees(-22))
                let head = Path(ellipseIn: CGRect(x: -22, y: -14, width: 44, height: 28))
                layer.fill(head, with: inkShading)
            }
        }
        .aspectRatio(100.0 / 130.0, contentMode: .fit)
    }

    private func shading(in context: GraphicsContext) -> GraphicsContext.Shading {
        if let tint {
            return .color(tint)
        }
        if flatInk {
            return .color(.ppInk)
        }
        return .linearGradient(
            Gradient(colors: [.ppInk2, .ppInk]),
            startPoint: CGPoint(x: 50, y: 0),
            endPoint: CGPoint(x: 50, y: 130)
        )
    }
}

#Preview("glyph · large") {
    QuarterNoteGlyph()
        .frame(width: 200, height: 260)
        .padding(40)
        .background(Color.ppBg)
}

#Preview("glyph · small solid") {
    QuarterNoteGlyph(flatInk: true)
        .frame(width: 32, height: 42)
        .padding(12)
        .background(Color.ppBg)
}
