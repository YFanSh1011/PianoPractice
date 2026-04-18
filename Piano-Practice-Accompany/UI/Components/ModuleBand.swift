import SwiftUI

/// A single colored band in a session timeline (§2.14). Fills its parent
/// vertically; horizontal extent driven by the caller's layout weights.
struct ModuleBand: View {
    let kind: ModuleKind
    let label: String

    var body: some View {
        Text(label)
            .font(PPFont.mono(11.5, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(kind.ppColor)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}
