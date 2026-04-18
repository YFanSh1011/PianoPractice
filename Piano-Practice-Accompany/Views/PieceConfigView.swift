import SwiftUI

/// Editable piece-level configuration panel (hi-fi §3.2 point 1 + 2).
/// Sits at the top of the Dashboard right pane. Live-edits write back
/// to AppState.
struct PieceConfigView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    private var piece: Piece? { state.piece(for: pieceId) }

    var body: some View {
        if let piece {
            VStack(alignment: .leading, spacing: 18) {
                identityBlock(piece: piece)
                tempoAndMeterBlock(piece: piece)
                if piece.detectedTempo != nil
                    && piece.detectedTempoAccepted == false
                    && piece.detectedTempoDismissed == false {
                    detectedTempoBanner(piece: piece)
                }
            }
        } else {
            EmptyView()
        }
    }

    // MARK: - Identity (name + composer)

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
        return VStack(alignment: .leading, spacing: 8) {
            Text("Piece").ppSectionLabel()
            TextField("Name", text: name)
                .font(PPFont.bodyStrong)
                .ppFieldStyle()
            TextField("Composer (optional)", text: composer)
                .font(PPFont.body)
                .ppFieldStyle()
        }
    }

    // MARK: - Target tempo + time signature + total bars

    private func tempoAndMeterBlock(piece: Piece) -> some View {
        let hasTempo = Binding(
            get: { piece.targetTempo != nil },
            set: { new in
                var p = piece
                p.targetTempo = new
                    ? (p.targetTempo ?? p.detectedTempo ?? 120)
                    : nil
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
        let beats = Binding(
            get: { piece.beatsPerMeasure ?? 4 },
            set: { new in
                var p = piece
                p.beatsPerMeasure = new
                state.updatePiece(p)
            }
        )
        // Use nil vs non-nil semantics — totalBars = 0 means "toggled on
        // but not yet filled in." The displayed BarNumberField shows "—"
        // for 0 and the user types their number.
        let hasBars = Binding(
            get: { piece.totalBars != nil },
            set: { new in
                var p = piece
                p.totalBars = new ? (p.totalBars ?? 0) : nil
                state.updatePiece(p)
            }
        )
        let bars = Binding(
            get: { piece.totalBars ?? 0 },
            set: { new in
                var p = piece
                p.totalBars = max(0, new)
                state.updatePiece(p)
            }
        )

        return VStack(alignment: .leading, spacing: 8) {
            Text("Targets").ppSectionLabel()
            Card(.tight) {
                VStack(spacing: 10) {
                    Toggle(isOn: hasTempo) {
                        Text("Target tempo")
                            .font(PPFont.body)
                    }
                    .tint(.ppAccent)
                    if piece.targetTempo != nil {
                        HStack {
                            Text("♩ =")
                                .font(PPFont.display(15, weight: .regular))
                                .foregroundStyle(Color.ppMuted)
                            Spacer()
                            TempoField(value: tempo)
                        }
                    }
                    Divider().overlay(Color.ppLine)
                    HStack {
                        Text("Time signature")
                            .font(PPFont.body)
                        Spacer()
                        BeatsPerMeasurePicker(value: beats, includeUnset: false)
                    }
                    Divider().overlay(Color.ppLine)
                    Toggle(isOn: hasBars) {
                        Text("Total bars")
                            .font(PPFont.body)
                    }
                    .tint(.ppAccent)
                    if hasBars.wrappedValue {
                        HStack {
                            Spacer()
                            BarNumberField(value: bars)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Detected tempo banner

    private func detectedTempoBanner(piece: Piece) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform.badge.magnifyingglass")
                .foregroundStyle(Color.ppAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Detected tempo: \(piece.detectedTempo ?? 0) BPM")
                    .font(PPFont.ui(12.5, weight: .medium))
                Text("Use as target?")
                    .font(PPFont.ui(11.5))
                    .foregroundStyle(Color.ppMuted)
            }
            Spacer()
            PPButton("Use", style: .accent, size: .sm) {
                var p = piece
                p.targetTempo = piece.detectedTempo
                p.detectedTempoAccepted = true
                state.updatePiece(p)
            }
            PPButton("Dismiss", style: .default, size: .sm) {
                var p = piece
                p.detectedTempoDismissed = true
                state.updatePiece(p)
            }
        }
        .padding(10)
        .background(Color.ppAccentWash)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(Color.ppAccentLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
    }
}
