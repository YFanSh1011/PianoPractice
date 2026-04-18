import SwiftUI

/// Thin capsule progress bar (§2.11). Value is clamped to 0...1.
struct PPProgress: View {
    let value: Double
    var tint: Color = .ppAccent

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.ppPaper2)
                Capsule()
                    .fill(tint)
                    .frame(width: g.size.width * max(0, min(1, value)))
            }
        }
        .frame(height: 6)
    }
}
