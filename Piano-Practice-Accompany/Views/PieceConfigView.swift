import SwiftUI

/// Editable piece-level configuration panel. Sits at the top of the
/// Dashboard right pane. Mirrors SegmentConfigView's style (inline live
/// edits, no modal sheet). Writes back to AppState on every change.
struct PieceConfigView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    private var piece: Piece? { state.piece(for: pieceId) }

    var body: some View {
        if let piece {
            form(for: piece)
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    private func form(for piece: Piece) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            identityBlock(piece: piece)
            tempoBlock(piece: piece)
            meterBlock(piece: piece)
            barsBlock(piece: piece)
            if piece.detectedTempo != nil
                && piece.detectedTempoAccepted == false
                && piece.detectedTempoDismissed == false {
                detectedTempoBanner(piece: piece)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Blocks

    private func identityBlock(piece: Piece) -> some View {
        let name = Binding(
            get: { piece.name },
            set: { new in
                var p = piece
                p.name = new
                state.updatePiece(p)
            }
        )
        let composer = Binding(
            get: { piece.composer ?? "" },
            set: { new in
                var p = piece
                let trimmed = new.trimmingCharacters(in: .whitespaces)
                p.composer = trimmed.isEmpty ? nil : new
                state.updatePiece(p)
            }
        )
        return VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Piece")
            TextField("Name", text: name)
                .textFieldStyle(.roundedBorder)
            TextField("Composer (optional)", text: composer)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func tempoBlock(piece: Piece) -> some View {
        let hasTempo = Binding(
            get: { piece.targetTempo != nil },
            set: { new in
                var p = piece
                if new {
                    p.targetTempo = p.targetTempo ?? p.detectedTempo ?? 120
                } else {
                    p.targetTempo = nil
                }
                state.updatePiece(p)
            }
        )
        let tempo = Binding(
            get: { piece.targetTempo ?? piece.detectedTempo ?? 120 },
            set: { new in
                var p = piece
                p.targetTempo = new
                state.updatePiece(p)
            }
        )
        return VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Target tempo")
            Toggle("Set a target tempo", isOn: hasTempo)
                .font(.subheadline)
            if piece.targetTempo != nil {
                HStack {
                    Spacer()
                    TempoField(value: tempo)
                }
            }
        }
    }

    private func meterBlock(piece: Piece) -> some View {
        let beats = Binding(
            get: { piece.beatsPerMeasure ?? 4 },
            set: { new in
                var p = piece
                p.beatsPerMeasure = new
                state.updatePiece(p)
            }
        )
        return VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Time signature")
            HStack {
                Text("Beats per measure")
                    .font(.subheadline)
                Spacer()
                BeatsPerMeasurePicker(value: beats, includeUnset: false)
            }
            Text("Sections can override this for a different time signature.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private func barsBlock(piece: Piece) -> some View {
        let hasBars = Binding(
            get: { (piece.totalBars ?? 0) > 0 },
            set: { new in
                var p = piece
                if new {
                    p.totalBars = p.totalBars ?? 0
                    if (p.totalBars ?? 0) == 0 { p.totalBars = 0 }
                } else {
                    p.totalBars = nil
                }
                state.updatePiece(p)
            }
        )
        let bars = Binding(
            get: { piece.totalBars ?? 0 },
            set: { new in
                var p = piece
                p.totalBars = new > 0 ? new : nil
                state.updatePiece(p)
            }
        )
        return VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Total bars")
            Toggle("I know the total bar count", isOn: hasBars)
                .font(.subheadline)
            if (piece.totalBars ?? 0) > 0 || hasBars.wrappedValue {
                HStack {
                    Text("Bars")
                        .font(.subheadline)
                    Spacer()
                    BarNumberField(value: bars)
                }
            }
        }
    }

    private func detectedTempoBanner(piece: Piece) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "waveform.badge.magnifyingglass")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Detected tempo: \(piece.detectedTempo ?? 0) BPM")
                    .font(.caption.weight(.medium))
                Text("Use as target?")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Use") {
                var p = piece
                p.targetTempo = piece.detectedTempo
                p.detectedTempoAccepted = true
                state.updatePiece(p)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)
            Button("Dismiss") {
                var p = piece
                p.detectedTempoDismissed = true
                state.updatePiece(p)
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
        }
        .padding(10)
        .background(Color(.tertiarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}
