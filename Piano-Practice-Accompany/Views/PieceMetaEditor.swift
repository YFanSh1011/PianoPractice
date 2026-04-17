import SwiftUI

struct PieceMetaEditor: View {
    @Bindable var state: AppState
    let pieceId: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var composer: String = ""
    @State private var targetTempo: Int = 120
    @State private var hasTargetTempo: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Piece") {
                    TextField("Name", text: $name)
                    TextField("Composer", text: $composer)
                }
                Section("Target tempo") {
                    Toggle("Set a target tempo", isOn: $hasTargetTempo)
                    if hasTargetTempo {
                        Stepper("\(targetTempo) BPM", value: $targetTempo, in: 40...240)
                    }
                }
            }
            .navigationTitle("Piece info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let piece = state.piece(for: pieceId) else { return }
        name = piece.name
        composer = piece.composer ?? ""
        if let t = piece.targetTempo {
            targetTempo = t
            hasTargetTempo = true
        } else {
            hasTargetTempo = false
            targetTempo = piece.detectedTempo ?? 120
        }
    }

    private func save() {
        guard var piece = state.piece(for: pieceId) else { return }
        piece.name = name.trimmingCharacters(in: .whitespaces)
        let comp = composer.trimmingCharacters(in: .whitespaces)
        piece.composer = comp.isEmpty ? nil : comp
        piece.targetTempo = hasTargetTempo ? targetTempo : nil
        state.updatePiece(piece)
        dismiss()
    }
}
