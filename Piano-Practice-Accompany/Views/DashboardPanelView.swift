import SwiftUI

/// Right pane on the piece's Dashboard / Session surfaces. Hi-fi style
/// (§3.2): ppPaper bg, 18pt section gaps, 20pt side padding, ordered —
/// Piece config → Sections list + selected stats → Past sessions.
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
            LazyVStack(alignment: .leading, spacing: 18) {
                PieceConfigView(state: state, pieceId: piece.id)
                if sortedSegments.isEmpty {
                    emptyState
                } else {
                    sectionsBlock
                    if let selected = selectedSegment {
                        SegmentStatsView(
                            state: state,
                            piece: piece,
                            segment: selected,
                            surface: surface,
                            onStartAdHocDrill: { onStartAdHocDrill(selected) }
                        )
                    }
                }
                pastSessionsBlock
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(Color.ppPaper)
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
        VStack(spacing: 10) {
            Image(systemName: "rectangle.dashed")
                .font(.system(size: 32))
                .foregroundStyle(Color.ppTert)
            Text("No segments yet")
                .font(PPFont.bodyStrong)
                .foregroundStyle(Color.ppInk)
            Text("Add segments to start tracking practice progress.")
                .font(PPFont.small)
                .foregroundStyle(Color.ppMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 10)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    // MARK: - Sections block

    private var sectionsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Sections · \(sortedSegments.count)")
                    .ppSectionLabel()
                Spacer()
            }
            VStack(spacing: 2) {
                ForEach(sortedSegments) { segment in
                    SegmentRowView(
                        segment: segment,
                        isChild: state.childrenOfMergedSegments(pieceId: piece.id).contains(segment.id),
                        piece: piece,
                        state: state,
                        isSelected: segment.id == selectedSegmentId,
                        onTap: { selectedSegmentId = segment.id }
                    )
                }
            }
            .padding(6)
            .background(Color.ppPaper2)
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous)
                    .strokeBorder(Color.ppLine, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: PPRadius.lg, style: .continuous))
        }
    }

    // MARK: - Past sessions

    private var pastSessionsBlock: some View {
        PastSessionsSection(state: state, pieceId: piece.id) { sid in
            reviewSessionId = sid
        }
    }
}

// MARK: - Selected segment stats card

/// Hi-fi segment stats card (§3.2 point 4). Card.subtle background, section
/// label + mode pill header, KPI grid (Current / Target / Clean%), progress
/// bar, meta row, and a rationale at the bottom.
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

    private var finalTempo: Int {
        segment.finalTargetTempo ?? piece.targetTempo ?? 120
    }

    private var progressValue: Double {
        let start = Double(segment.targetTempo)
        let end = Double(finalTempo)
        guard end > start else { return 1 }
        let pct = (Double(segment.currentTempo) - start) / (end - start)
        return max(0, min(1, pct))
    }

    private var cleanRateText: String {
        guard let rate = stats.cleanRateAtCurrentTempo else { return "—" }
        return "\(Int(round(rate * 100)))%"
    }

    private var lastAttemptText: String? {
        guard let a = stats.lastAttempt else { return nil }
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return fmt.localizedString(for: a.startedAt, relativeTo: Date())
    }

    private var showAdHocDrillButton: Bool {
        guard surface == .session else { return false }
        return state.currentModule?.kind == .freePractice
    }

    var body: some View {
        Card(.subtle) {
            VStack(alignment: .leading, spacing: 12) {
                headerRow
                kpiRow
                PPProgress(value: progressValue)
                metaRow
                Divider().overlay(Color.ppLine)
                rationaleBlock
                if showAdHocDrillButton {
                    PPButton("▶ Start drill on this section", style: .accent, size: .md) {
                        onStartAdHocDrill()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Selected section").ppSectionLabel()
                Text(segment.name)
                    .font(PPFont.display(18, weight: .medium))
                    .foregroundStyle(Color.ppInk)
                    .lineLimit(1)
                if let r = barRangeText {
                    Text(r)
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppMuted)
                }
            }
            Spacer()
            Pill(segment.defaultDrillMode.label, style: .default)
        }
    }

    private var kpiRow: some View {
        HStack(spacing: 8) {
            KPI("Current", value: "\(segment.currentTempo)", unit: "bpm")
            KPI("Target", value: "\(segment.targetTempo)", unit: "bpm")
            KPI("Clean", value: cleanRateText, unit: nil)
        }
    }

    private var metaRow: some View {
        HStack(spacing: 8) {
            Text("\(stats.attemptCount) attempt\(stats.attemptCount == 1 ? "" : "s")")
            if let last = lastAttemptText {
                Text("·").foregroundStyle(Color.ppLineStrong)
                Text("last \(last)")
            }
            Spacer()
            Text("Final \(finalTempo) bpm")
        }
        .font(PPFont.ui(12))
        .foregroundStyle(Color.ppMuted)
    }

    private var rationaleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recommendation").ppSectionLabel()
            Text(stats.rationale)
                .font(PPFont.small)
                .foregroundStyle(Color.ppInk2)
        }
    }
}
