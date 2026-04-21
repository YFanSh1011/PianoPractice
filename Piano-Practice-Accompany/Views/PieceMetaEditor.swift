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
    @State private var beatUnit: Int = 4
    @State private var beatGrouping: [Int] = [2, 2]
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
                    LabeledContent("Meter") {
                        TimeSignatureMenu(
                            beatsPerMeasure: $beatsPerMeasure,
                            beatUnit: $beatUnit,
                            beatGrouping: $beatGrouping
                        )
                    }
                    if PieceMetaEditor.isCompositeMeter(beatsPerMeasure) {
                        LabeledContent("Grouping") {
                            BeatGroupingMenu(
                                beatsPerMeasure: beatsPerMeasure,
                                grouping: $beatGrouping
                            )
                        }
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
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                                  || !groupingIsValid)
                }
            }
            .onAppear(perform: load)
            .onChange(of: beatsPerMeasure) { _, newValue in
                // When the numerator changes, re-snap the grouping to the
                // canonical default so stale values from the previous meter
                // don't leak (e.g., switching 4/4 → 3/4 shouldn't leave a
                // `[2, 2]` sum-mismatch).
                if beatGrouping.reduce(0, +) != newValue {
                    beatGrouping = Piece.defaultBeatGrouping(forBeatsPerMeasure: newValue)
                }
            }
        }
    }

    private var groupingIsValid: Bool {
        beatGrouping.reduce(0, +) == beatsPerMeasure && beatGrouping.allSatisfy { $0 > 0 }
    }

    static func isCompositeMeter(_ beats: Int) -> Bool {
        beats == 5 || beats == 7 || beats == 11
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
        beatsPerMeasure = piece.resolvedBeatsPerMeasure
        beatUnit = piece.resolvedBeatUnit
        beatGrouping = piece.resolvedBeatGrouping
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
        piece.beatUnit = beatUnit
        // Store the grouping only when it differs from the canonical default
        // — keeps the persisted data compact for the common 4/4, 3/4 cases.
        let defaultGrouping = Piece.defaultBeatGrouping(forBeatsPerMeasure: beatsPerMeasure)
        piece.beatGrouping = (beatGrouping == defaultGrouping) ? nil : beatGrouping
        piece.totalBars = hasTotalBars ? max(0, totalBars) : nil
        state.updatePiece(piece)
        dismiss()
    }
}

// MARK: - Time signature menu

/// Canonical list of time signatures the app supports for accent patterns.
/// The unit is cosmetic; the metronome accent logic reads the numerator
/// and grouping only.
private struct TimeSignatureOption: Hashable {
    let beatsPerMeasure: Int
    let beatUnit: Int
    var display: String { "\(beatsPerMeasure)/\(beatUnit)" }
}

private let timeSignatureOptions: [TimeSignatureOption] = [
    .init(beatsPerMeasure: 2, beatUnit: 4),
    .init(beatsPerMeasure: 3, beatUnit: 4),
    .init(beatsPerMeasure: 4, beatUnit: 4),
    .init(beatsPerMeasure: 5, beatUnit: 4),
    .init(beatsPerMeasure: 5, beatUnit: 8),
    .init(beatsPerMeasure: 6, beatUnit: 8),
    .init(beatsPerMeasure: 7, beatUnit: 4),
    .init(beatsPerMeasure: 7, beatUnit: 8),
    .init(beatsPerMeasure: 9, beatUnit: 8),
    .init(beatsPerMeasure: 11, beatUnit: 8),
    .init(beatsPerMeasure: 12, beatUnit: 8),
]

struct TimeSignatureMenu: View {
    @Binding var beatsPerMeasure: Int
    @Binding var beatUnit: Int
    @Binding var beatGrouping: [Int]

    var body: some View {
        Menu {
            ForEach(timeSignatureOptions, id: \.self) { opt in
                Button(opt.display) {
                    beatsPerMeasure = opt.beatsPerMeasure
                    beatUnit = opt.beatUnit
                    // Snap grouping to the canonical default whenever the
                    // user picks a meter — they can still tweak composite
                    // meters via the separate grouping picker below.
                    beatGrouping = Piece.defaultBeatGrouping(
                        forBeatsPerMeasure: opt.beatsPerMeasure)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text("\(beatsPerMeasure)/\(beatUnit)")
                    .font(.body.monospacedDigit())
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
}

// MARK: - Grouping menu

/// Offers the reasonable groupings for a composite meter. 11/8 is the
/// open case — there's no single canonical answer so we enumerate the
/// common rock/prog groupings (3+3+3+2, 2+3+3+3, 3+2+3+3, 3+3+2+3,
/// 4+3+2+2 etc.). Users pick whichever matches their piece.
struct BeatGroupingMenu: View {
    let beatsPerMeasure: Int
    @Binding var grouping: [Int]

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { opt in
                Button(label(for: opt)) { grouping = opt }
            }
        } label: {
            HStack(spacing: 4) {
                Text(label(for: grouping))
                    .font(.body.monospacedDigit())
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

    private var options: [[Int]] {
        switch beatsPerMeasure {
        case 5: return [[3, 2], [2, 3]]
        case 7: return [[4, 3], [3, 4], [2, 2, 3], [2, 3, 2], [3, 2, 2]]
        case 11:
            return [
                [3, 3, 3, 2],
                [2, 3, 3, 3],
                [3, 2, 3, 3],
                [3, 3, 2, 3],
                [4, 3, 2, 2],
                [2, 2, 3, 4],
            ]
        default:
            // No composite choices for simple meters — the caller shouldn't
            // be showing this picker in the first place.
            return [grouping]
        }
    }

    private func label(for grouping: [Int]) -> String {
        grouping.map(String.init).joined(separator: "+")
    }
}
