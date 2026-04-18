import SwiftUI

/// Custom 2-way (or 3-way) segmented control (§2.6). Selected pill has
/// a paper background + small shadow; unselected options are muted text.
struct PPSegmentedControl<Value: Hashable>: View {
    struct Option: Identifiable {
        let id: Value
        let label: String
        var value: Value { id }
    }

    let options: [Option]
    @Binding var selection: Value

    init(options: [Option], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        selection = option.id
                    }
                } label: {
                    Text(option.label)
                        .font(PPFont.ui(13, weight: .medium))
                        .foregroundStyle(selection == option.id ? Color.ppInk : Color.ppMuted)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                        .background(
                            Group {
                                if selection == option.id {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(Color.ppPaper)
                                        .ppShadowSm()
                                }
                            }
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color.ppPaper2)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
    }
}
