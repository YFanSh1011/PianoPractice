import SwiftUI

struct SessionRecommendationView: View {
    @Bindable var state: AppState
    let piece: Piece
    @Environment(\.dismiss) private var dismiss

    @State private var orderedIds: [UUID] = []
    @State private var warmUpId: UUID?
    @State private var suggestWholePiece: Bool = false
    @State private var wholePieceChecked: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let warmUpId, let seg = state.segment(for: warmUpId) {
                        row(for: seg,
                            header: "Warm-up",
                            tempo: RecommendationEngine.warmUpTempo(for: seg),
                            isWarmUp: true)
                    }
                    ForEach(orderedIds.filter { $0 != warmUpId }, id: \.self) { id in
                        if let seg = state.segment(for: id) {
                            row(for: seg,
                                header: headerFor(seg),
                                tempo: seg.currentTempo,
                                isWarmUp: false)
                        }
                    }
                    .onMove(perform: move)
                    .onDelete(perform: delete)

                    if suggestWholePiece {
                        Toggle(isOn: $wholePieceChecked) {
                            VStack(alignment: .leading) {
                                Text("Optional: play through the whole piece")
                                    .font(.subheadline.weight(.medium))
                                Text("Suggested — ≥ 80% of your segments are near target")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Today's session · \(piece.name)")
                        .textCase(nil)
                } footer: {
                    Text("Drag to reorder. Swipe to remove.")
                        .font(.caption)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .principal) {
                    EditButton()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { start() }
                        .disabled(orderedIds.isEmpty)
                }
            }
            .environment(\.editMode, .constant(.active))
            .onAppear(perform: load)
        }
    }

    private func headerFor(_ seg: Segment) -> String {
        switch seg.status {
        case .active: return "Active"
        case .maintenance: return "Maintenance"
        case .archived: return "Archived"
        }
    }

    private func row(for seg: Segment, header: String, tempo: Int, isWarmUp: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(header.uppercased())
                .font(.caption2)
                .foregroundStyle(isWarmUp ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(HierarchicalShapeStyle.secondary))
            Text(seg.name)
                .font(.headline)
            Text("at \(tempo) BPM · \(seg.defaultDrillMode.label) mode")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var filtered = orderedIds.filter { $0 != warmUpId }
        filtered.move(fromOffsets: source, toOffset: destination)
        var combined: [UUID] = []
        if let warmUpId { combined.append(warmUpId) }
        combined.append(contentsOf: filtered)
        orderedIds = combined
    }

    private func delete(at offsets: IndexSet) {
        var filtered = orderedIds.filter { $0 != warmUpId }
        filtered.remove(atOffsets: offsets)
        var combined: [UUID] = []
        if let warmUpId { combined.append(warmUpId) }
        combined.append(contentsOf: filtered)
        orderedIds = combined
    }

    private func load() {
        let rec = RecommendationEngine.recommend(
            for: piece.id,
            pieces: state.pieces,
            segments: state.segments
        )
        warmUpId = rec.warmUpSegmentId
        orderedIds = rec.orderedSegmentIds
        suggestWholePiece = rec.suggestWholePieceRun
    }

    private func start() {
        let ids = orderedIds
        guard !ids.isEmpty else { return }
        let session = Session(
            startedAt: Date(),
            pieceIds: [piece.id],
            attemptIds: []
        )
        state.addSession(session)
        state.currentSession = session
        state.drillQueue = ids
        state.drillIndex = 0
        if let firstId = ids.first, let firstSegment = state.segment(for: firstId) {
            let tempo = (firstId == warmUpId)
                ? RecommendationEngine.warmUpTempo(for: firstSegment)
                : firstSegment.currentTempo
            state.currentDrill = DrillState(
                segmentId: firstSegment.id,
                mode: firstSegment.defaultDrillMode,
                tempo: tempo
            )
        }
        dismiss()
    }
}
