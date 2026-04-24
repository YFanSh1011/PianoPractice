import SwiftUI

/// Right pane on the piece's Dashboard / Session surfaces. Hi-fi style
/// (§3.2): ppPaper bg, 18pt section gaps, 20pt side padding, ordered —
/// Piece config → Sections list + selected stats → Past sessions.
struct DashboardPanelView: View {
    @Bindable var state: AppState
    let piece: Piece
    let surface: PieceSurface
    @Binding var selectedSegmentId: UUID?
    let onAddRegion: () -> Void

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
                        SegmentPanelView(
                            state: state,
                            segmentId: selected.id,
                            surface: surface,
                            onAddRegion: onAddRegion,
                            onDeleted: {
                                // Pick the nearest remaining segment, or clear.
                                let remaining = GeometricSort.sortedForDisplay(
                                    pieceSegments: state.segments(for: piece.id)
                                )
                                selectedSegmentId = remaining.first?.id
                            }
                        )
                    }
                }
                pastSessionsBlock
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
        .background(Color.ppPaper)
        .fullScreenCover(item: Binding(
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
