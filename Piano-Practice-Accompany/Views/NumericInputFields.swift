import SwiftUI

/// Tap-to-type bar-number entry with ±1 buttons. 0 means "not set".
struct BarNumberField: View {
    @Binding var value: Int
    var maximum: Int = 999

    @State private var editing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Button {
                value = max(0, value - 1)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Button {
                begin()
            } label: {
                Group {
                    if editing {
                        TextField("", text: $draft)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.center)
                            .focused($focused)
                            .onSubmit { commit() }
                            .frame(minWidth: 48)
                    } else {
                        Text(value == 0 ? "—" : "\(value)")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(value == 0 ? .tertiary : .primary)
                            .frame(minWidth: 36)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(editing ? Color.accentColor : Color(.separator),
                                lineWidth: editing ? 2 : 0.5)
                )
            }
            .buttonStyle(.plain)

            Button {
                value = min(maximum, value + 1)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            if editing {
                Button("Done") { commit() }
                    .font(.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
            }
        }
    }

    private func begin() {
        draft = value == 0 ? "" : String(value)
        editing = true
        DispatchQueue.main.async { focused = true }
    }

    private func commit() {
        defer {
            editing = false
            focused = false
        }
        if draft.isEmpty {
            value = 0
        } else if let parsed = Int(draft) {
            value = max(0, min(maximum, parsed))
        }
    }
}

/// Picker for common time-signature numerators. 0 means "unset" when
/// `includeUnset` is true.
struct BeatsPerMeasurePicker: View {
    @Binding var value: Int
    var includeUnset: Bool = false
    private let commonValues: [Int] = [2, 3, 4, 5, 6, 7, 8, 9, 12]

    var body: some View {
        Menu {
            if includeUnset {
                Button("Use piece default") { value = 0 }
            }
            ForEach(commonValues, id: \.self) { v in
                Button("\(v) beats/measure") { value = v }
            }
        } label: {
            HStack(spacing: 4) {
                Text(displayText)
                    .font(.body.monospacedDigit())
                    .foregroundStyle(value == 0 ? .tertiary : .primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(.separator), lineWidth: 0.5)
            )
        }
    }

    private var displayText: String {
        if value == 0 { return includeUnset ? "Piece default" : "—" }
        return "\(value)"
    }
}
