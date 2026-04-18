import SwiftUI

/// Shared inset-field styling (§2.9). Use for editable or read-only rows
/// that should match the hi-fi field look.
struct PPFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.ppPaper2)
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                    .strokeBorder(Color.ppLine, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
    }
}

extension View {
    func ppFieldStyle() -> some View {
        modifier(PPFieldStyle())
    }
}
