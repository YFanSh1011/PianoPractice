import SwiftUI

/// Right pane on the piece's Dashboard / Session surfaces. Shows the full
/// segment list and, when a segment is selected, an inline stats panel.
struct DashboardPanelView: View {
    let state: AppState
    let piece: Piece
    let surface: PieceSurface
    @Binding var selectedSegmentId: UUID?
    let onStartAdHocDrill: (Segment) -> Void

    @State private var reviewSessionId: UUID?

    private var sortedSegments: [Segment] {
        GeometricSort.sortedForDisplay(pieceSegments: state.segments(for: piece.id))
    }

    private var selectedSegment: Segment? {
        guard let id = selectedSegmentId else { return nil }
        return state.segment(for: id)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                PieceInfoCard(piece: piece, state: state)
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                if sortedSegments.isEmpty {
                    emptyState
                        .padding(.top, 32)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Sections")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 4)
                        segmentList
                        if let selected = selectedSegment {
                            Divider().padding(.vertical, 8)
                            SegmentStatsView(
                                state: state,
                                piece: piece,
                                segment: selected,
                                surface: surface,
                                onStartAdHocDrill: { onStartAdHocDrill(selected) }
                            )
                            .padding(.horizontal, 12)
                            .padding(.bottom, 16)
                        }
                    }
                }
                PastSessionsSection(state: state, pieceId: piece.id) { sid in
                    reviewSessionId = sid
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .sheet(item: Binding(
            get: { reviewSessionId.map { PastSessionRef(id: $0) } },
            set: { reviewSessionId = $0?.id }
        )) { ref in
            SessionReviewView(state: state, sessionId: ref.id)
        }
    }

    private struct PastSessionRef: Identifiable {
        let id: UUID
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "rectangle.dashed")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("No segments yet")
                .font(.headline)
            Text("Add segments to start tracking practice progress.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var segmentList: some View {
        VStack(spacing: 4) {
            ForEach(sortedSegments) { segment in
                SegmentRowView(
                    segment: segment,
                    isChild: state.childrenOfMergedSegments(pieceId: piece.id).contains(segment.id),
                    piece: piece,
                    state: state,
                    isSelected: segment.id == selectedSegmentId,
                    onTap: { selectedSegmentId = segment.id }
                )
                .padding(.horizontal, 8)
            }
        }
        .padding(.vertical, 8)
    }
}

/// Inline stats for the currently selected segment on the dashboard.
struct SegmentStatsView: View {
    let state: AppState
    let piece: Piece
    let segment: Segment
    let surface: PieceSurface
    let onStartAdHocDrill: () -> Void

    private var stats: SegmentStats.Summary {
        SegmentStats.summary(for: segment, piece: piece, allAttempts: state.attempts)
    }

    private var barRangeText: String? {
        if let s = segment.barStart, let e = segment.barEnd, s > 0, e > 0 {
            return s == e ? "Bar \(s)" : "Bars \(s)-\(e)"
        }
        return nil
    }

    private var drillConfigText: String {
        switch segment.defaultDrillMode {
        case .rep: return "Rep mode · target \(segment.repModeTargetReps) consecutive clean"
        case .time: return "Time mode · \(segment.timeModeDurationSeconds)s"
        }
    }

    private var lastAttemptText: String? {
        guard let a = stats.lastAttempt else { return nil }
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return fmt.localizedString(for: a.startedAt, relativeTo: Date())
    }

    private var cleanRateText: String? {
        guard let rate = stats.cleanRateAtCurrentTempo else { return nil }
        return "\(Int(round(rate * 100)))% clean at \(segment.currentTempo) BPM"
    }

    private var showAdHocDrillButton: Bool {
        guard surface == .session else { return false }
        return state.currentModule?.kind == .freePractice
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            identityBlock
            drillConfigBlock
            progressBlock
            rationaleBlock
            if showAdHocDrillButton {
                Button {
                    onStartAdHocDrill()
                } label: {
                    Label("Start drill on this segment", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var identityBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(segment.name)
                .font(.headline)
            HStack(spacing: 6) {
                if let r = barRangeText {
                    Text(r)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if segment.bounds.count > 1 {
                    if barRangeText != nil { Text("·").foregroundStyle(.tertiary) }
                    Text("\(segment.bounds.count) regions")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if segment.kind == .merged {
                    if barRangeText != nil || segment.bounds.count > 1 {
                        Text("·").foregroundStyle(.tertiary)
                    }
                    Text("Merged")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var drillConfigBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Drill config")
            Text(drillConfigText)
                .font(.subheadline)
            HStack(spacing: 16) {
                Text("Current: \(segment.currentTempo) BPM")
                Text("Target: \(segment.targetTempo) BPM")
                if let final = segment.finalTargetTempo ?? piece.targetTempo {
                    Text("Final: \(final) BPM")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var progressBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Progress")
            HStack(spacing: 16) {
                Text("\(stats.attemptCount) attempt\(stats.attemptCount == 1 ? "" : "s")")
                if let c = cleanRateText {
                    Text(c)
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            if let last = lastAttemptText {
                Text("Last: \(last)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var rationaleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Recommendation")
            Text(stats.rationale)
                .font(.subheadline)
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}

/// Small card shown above the section list summarising the piece itself.
struct PieceInfoCard: View {
    let piece: Piece
    let state: AppState

    private var topLevelSegments: [Segment] {
        let all = state.segments(for: piece.id)
        let children = Set(all.compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }.flatMap { $0 })
        return all.filter { !children.contains($0.id) }
    }

    private var segmentCount: Int { topLevelSegments.count }

    private var totalBarCount: Int? {
        let ends = state.segments(for: piece.id).compactMap { $0.barEnd }.filter { $0 > 0 }
        return ends.max()
    }

    private var beatsPerMeasure: Int { piece.beatsPerMeasure ?? 4 }

    private var targetTempoText: String {
        if let t = piece.targetTempo { return "\(t) BPM" }
        if let d = piece.detectedTempo { return "\(d) BPM (detected)" }
        return "—"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(piece.name)
                    .font(.title3.bold())
                    .lineLimit(2)
                if let composer = piece.composer, !composer.isEmpty {
                    Text(composer)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                infoRow(label: "Target tempo", value: targetTempoText)
                infoRow(label: "Beats/measure", value: "\(beatsPerMeasure)")
                infoRow(label: "Sections", value: "\(segmentCount)")
                if let declared = piece.totalBars, declared > 0 {
                    infoRow(label: "Total bars", value: "\(declared)")
                } else if let total = totalBarCount {
                    infoRow(label: "Bar count (from sections)", value: "~\(total)")
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospacedDigit().weight(.medium))
        }
    }
}
