import SwiftUI

struct PieceMetaEditor: View {
    @Bindable var state: AppState
    let pieceId: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var composer: String = ""
    @State private var targetTempo: Int = 120
    @State private var hasTargetTempo: Bool = false
    @State private var beatsPerMeasure: Int = 4
    @State private var hasTotalBars: Bool = false
    @State private var totalBars: Int = 0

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
                        LabeledContent("Tempo") {
                            TempoField(value: $targetTempo)
                        }
                    }
                }
                Section("Time signature") {
                    LabeledContent("Beats per measure") {
                        BeatsPerMeasurePicker(value: $beatsPerMeasure, includeUnset: false)
                    }
                    Text("Segments can override this if a section is in a different time signature.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("Total bars") {
                    Toggle("I know the total bar count", isOn: $hasTotalBars)
                    if hasTotalBars {
                        LabeledContent("Bars") {
                            BarNumberField(value: $totalBars)
                        }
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
        beatsPerMeasure = piece.beatsPerMeasure ?? 4
        // nil vs non-nil: totalBars = 0 counts as "on but unset".
        if let t = piece.totalBars {
            totalBars = t
            hasTotalBars = true
        } else {
            hasTotalBars = false
            totalBars = 0
        }
    }

    private func save() {
        guard var piece = state.piece(for: pieceId) else { return }
        piece.name = name.trimmingCharacters(in: .whitespaces)
        let comp = composer.trimmingCharacters(in: .whitespaces)
        piece.composer = comp.isEmpty ? nil : comp
        piece.targetTempo = hasTargetTempo ? targetTempo : nil
        piece.beatsPerMeasure = beatsPerMeasure
        piece.totalBars = hasTotalBars ? max(0, totalBars) : nil
        state.updatePiece(piece)
        dismiss()
    }
}
