import SwiftUI

/// Tempo editor: tap the number to type a new value with the numeric
/// keypad; use the ± buttons for quick ±5 BPM nudges. Enforces [minimum,
/// maximum] bounds (defaults to 40...240, matching stepper constraints).
struct TempoField: View {
    @Binding var value: Int
    var minimum: Int = 40
    var maximum: Int = 240
    var step: Int = 5
    var showsBPMLabel: Bool = true

    @State private var editing = false
    @State private var draft: String = ""
    @FocusState private var keypadFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Button {
                decrement()
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Button {
                beginEditing()
            } label: {
                HStack(spacing: 4) {
                    if editing {
                        TextField("", text: $draft)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.center)
                            .focused($keypadFocused)
                            .onSubmit { commit() }
                            .frame(minWidth: 60)
                    } else {
                        Text("\(value)")
                            .font(.body.monospacedDigit().weight(.semibold))
                            .frame(minWidth: 44)
                    }
                    if showsBPMLabel {
                        Text("BPM")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(editing ? Color.accentColor : Color(.separator), lineWidth: editing ? 2 : 0.5)
                )
            }
            .buttonStyle(.plain)

            Button {
                increment()
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            if editing {
                Button("Done") { commit() }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private func beginEditing() {
        draft = String(value)
        editing = true
        DispatchQueue.main.async {
            keypadFocused = true
        }
    }

    private func commit() {
        defer {
            editing = false
            keypadFocused = false
        }
        guard let parsed = Int(draft) else { return }
        value = clamp(parsed)
    }

    private func clamp(_ v: Int) -> Int {
        max(minimum, min(maximum, v))
    }

    private func increment() {
        value = clamp(value + step)
    }

    private func decrement() {
        value = clamp(value - step)
    }
}
