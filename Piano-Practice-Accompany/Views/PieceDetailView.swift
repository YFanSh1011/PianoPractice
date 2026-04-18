import SwiftUI
import PDFKit

struct PieceDetailView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    @State private var selectedSegmentId: UUID?
    @State private var editSheetSegmentId: UUID?
    @State private var showStartSession = false
    @State private var showSessionControls = false
    @State private var showSegmentationReturnPrompt = false
    @State private var showDeleteConfirm = false
    @State private var showMetaEditor = false
    @State private var fallbackSegmentIndex: Int = 1

    private var piece: Piece? { state.piece(for: pieceId) }
    private var segments: [Segment] { state.segments(for: pieceId) }

    private var surface: PieceSurface { state.surface(for: pieceId) }

    private var sessionActiveForThisPiece: Bool {
        state.currentSession?.pieceId == pieceId
    }

    private var drawingEnabled: Bool { surface == .edit }

    var body: some View {
        Group {
            if let piece {
                HStack(spacing: 0) {
                    pdfSide(piece: piece)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Divider()
                    rightPane(piece: piece)
                        .frame(width: 340)
                        .background(Color(.systemBackground))
                }
            } else {
                ProgressView()
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    if surface == .edit {
                        exitEditMode()
                    }
                    state.selectedPieceId = nil
                } label: {
                    Label("Library", systemImage: "chevron.backward")
                }
            }
            ToolbarItem(placement: .principal) {
                Text(piece?.name ?? "")
                    .font(.headline)
                    .lineLimit(1)
            }
            ToolbarItem(placement: .topBarTrailing) {
                surfaceToolbarLeading
            }
            ToolbarItem(placement: .topBarTrailing) {
                if sessionActiveForThisPiece {
                    SessionIndicatorView(state: state) {
                        showSessionControls = true
                    }
                } else if surface != .edit {
                    Button {
                        showStartSession = true
                    } label: {
                        Label("Start session", systemImage: "play.fill")
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showMetaEditor = true } label: {
                        Label("Edit piece info", systemImage: "pencil")
                    }
                    Button(role: .destructive) { showDeleteConfirm = true } label: {
                        Label("Delete piece", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showStartSession) {
            if let piece {
                StartSessionSheet(state: state, piece: piece)
            }
        }
        .sheet(isPresented: $showSessionControls) {
            SessionControlsPanel(state: state) {
                showSessionControls = false
            }
        }
        .sheet(isPresented: $showSegmentationReturnPrompt) {
            SegmentationReturnPrompt(state: state) {
                showSegmentationReturnPrompt = false
            }
            .presentationDetents([.medium])
        }
        .sheet(item: Binding(get: {
            editSheetSegmentId.flatMap { id in state.segment(for: id) }
        }, set: { seg in
            editSheetSegmentId = seg?.id
        })) { segment in
            SegmentDetailSheet(state: state, segmentId: segment.id)
        }
        .sheet(isPresented: $showMetaEditor) {
            if let piece {
                PieceMetaEditor(state: state, pieceId: piece.id)
            }
        }
        .confirmationDialog("Delete this piece?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                let id = pieceId
                state.selectedPieceId = nil
                state.editingPieceId = nil
                state.deletePiece(id: id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All segments, attempts, and the PDF file will be removed.")
        }
    }

    @ViewBuilder
    private var surfaceToolbarLeading: some View {
        if surface == .edit {
            Button {
                exitEditMode()
            } label: {
                Label("Done", systemImage: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        } else {
            Button {
                enterEditMode()
            } label: {
                Label("Edit segments", systemImage: "pencil")
            }
        }
    }

    // MARK: - PDF side

    private func pdfSide(piece: Piece) -> some View {
        ZStack(alignment: .top) {
            PDFReaderView(
                pdfFilename: piece.pdfFilename,
                segments: segments,
                selectedSegmentId: selectedSegmentId,
                drawingEnabled: drawingEnabled,
                extendingSegmentId: state.activeExtensionSegmentId,
                onTapSegment: { id in
                    selectedSegmentId = id
                    // Open the detail sheet only in Edit surface. Dashboard /
                    // Session just select the segment inline.
                    if surface == .edit {
                        editSheetSegmentId = id
                    }
                },
                onRectangleDrawn: { pageIndex, rect in
                    handleDrawnRectangle(pageIndex: pageIndex, rect: rect, piece: piece)
                }
            )
            .background(Color(.secondarySystemBackground))

            if surface == .edit {
                VStack(spacing: 10) {
                    editBanner
                    if let action = state.lastDrawnAction {
                        lastDrawnToast(action: action)
                    }
                }
                .padding(12)
            }
        }
    }

    // MARK: - Right pane

    @ViewBuilder
    private func rightPane(piece: Piece) -> some View {
        VStack(spacing: 0) {
            if shouldShowTempoBanner(piece: piece) {
                tempoBanner(piece: piece)
            }
            switch surface {
            case .dashboard, .session:
                dashboardRightPane(piece: piece)
            case .edit:
                editRightPane(piece: piece)
            }
        }
    }

    private func dashboardRightPane(piece: Piece) -> some View {
        VStack(spacing: 0) {
            if segments.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "rectangle.dashed")
                        .font(.system(size: 36))
                        .foregroundStyle(.tertiary)
                    Text("No segments yet")
                        .font(.headline)
                    Text("Add segments to begin tracking progress.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    Button {
                        enterEditMode()
                    } label: {
                        Label("Add segments", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                DashboardPanelView(
                    state: state,
                    piece: piece,
                    surface: surface,
                    selectedSegmentId: $selectedSegmentId,
                    onStartAdHocDrill: startAdHocDrill
                )
            }
        }
    }

    private func editRightPane(piece: Piece) -> some View {
        VStack(spacing: 0) {
            if segments.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "rectangle.dashed")
                        .font(.system(size: 36))
                        .foregroundStyle(.tertiary)
                    Text("Draw a rectangle on the PDF to create your first segment.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(GeometricSort.sortedForDisplay(pieceSegments: segments)) { segment in
                        SegmentRowView(
                            segment: segment,
                            isChild: state.childrenOfMergedSegments(pieceId: pieceId).contains(segment.id),
                            piece: piece,
                            state: state,
                            onTap: {
                                selectedSegmentId = segment.id
                                editSheetSegmentId = segment.id
                            }
                        )
                        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    // MARK: - Edit banner + toast

    private var editBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: state.activeExtensionSegmentId == nil
                  ? "rectangle.dashed"
                  : "plus.rectangle.on.rectangle")
            VStack(alignment: .leading, spacing: 2) {
                Text(state.activeExtensionSegmentId == nil
                     ? "Each rectangle creates a new segment"
                     : extendingBannerText)
                    .font(.subheadline.weight(.medium))
                Text(state.activeExtensionSegmentId == nil
                     ? "One finger draws · two fingers pan · pinch to zoom"
                     : "Draw the next region for this segment.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                exitEditMode()
            } label: {
                Text("Done").bold()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.separator)))
        .shadow(radius: 2)
    }

    private var extendingBannerText: String {
        guard let id = state.activeExtensionSegmentId,
              let name = state.segment(for: id)?.name else {
            return "Extending a segment"
        }
        return "Extending \(name)"
    }

    private func lastDrawnToast(action: LastDrawnAction) -> some View {
        let segment = state.segment(for: action.segmentId)
        let verb: String = {
            switch action {
            case .created: return "New segment"
            case .extended: return "Added region to"
            }
        }()
        return HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            VStack(alignment: .leading, spacing: 2) {
                Text(verb)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(segment?.name ?? "(removed)")
                    .font(.subheadline.weight(.medium))
            }
            Spacer()
            Button {
                undoLastDrawnAction(action: action)
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            Button {
                state.activeExtensionSegmentId = action.segmentId
            } label: {
                Label("Add region", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(segment == nil || segment?.kind == .merged || state.activeExtensionSegmentId == action.segmentId)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.separator)))
        .shadow(radius: 2)
    }

    private func undoLastDrawnAction(action: LastDrawnAction) {
        switch action {
        case .created(let id):
            state.deleteSegment(id: id)
            if selectedSegmentId == id { selectedSegmentId = nil }
        case .extended(let id, let regionIndex):
            if var segment = state.segment(for: id),
               segment.bounds.indices.contains(regionIndex) {
                segment.bounds.remove(at: regionIndex)
                if segment.bounds.isEmpty {
                    state.deleteSegment(id: id)
                } else {
                    state.updateSegment(segment)
                }
            }
        }
        state.lastDrawnAction = nil
        state.activeExtensionSegmentId = nil
    }

    // MARK: - Surface transitions

    private func enterEditMode() {
        // If a session is active on this piece and we're not already in a
        // segmentation module, atomically switch the module so the session
        // timeline reflects the segmentation work (§4.11 addendum).
        if sessionActiveForThisPiece, state.currentModule?.kind != .segmentation {
            state.segmentationReturnKind = state.currentModule?.kind
            state.switchModule(to: .segmentation)
        }
        state.editingPieceId = pieceId
        state.segmentationModeActive = true
    }

    private func exitEditMode() {
        state.editingPieceId = nil
        state.segmentationModeActive = false
        state.activeExtensionSegmentId = nil
        state.lastDrawnAction = nil
        if sessionActiveForThisPiece, state.currentModule?.kind == .segmentation {
            showSegmentationReturnPrompt = true
        }
    }

    private func startAdHocDrill(segment: Segment) {
        guard state.currentSession != nil else { return }
        state.currentDrill = DrillState(
            segmentId: segment.id,
            mode: segment.defaultDrillMode,
            tempo: segment.currentTempo
        )
        state.drillQueue = [segment.id]
        state.drillIndex = 0
        state.activeCover = .drill
    }

    // MARK: - Tempo banner (OCR)

    private func shouldShowTempoBanner(piece: Piece) -> Bool {
        piece.detectedTempo != nil
        && piece.detectedTempoAccepted == false
        && piece.detectedTempoDismissed == false
    }

    private func tempoBanner(piece: Piece) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Detected tempo: \(piece.detectedTempo ?? 0) BPM")
                    .font(.subheadline.weight(.medium))
                Text("Use as the piece's target?")
                    .font(.caption)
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
            .controlSize(.small)
            Button("Dismiss") {
                var p = piece
                p.detectedTempoDismissed = true
                state.updatePiece(p)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground))
    }

    // MARK: - Draw handling

    private func handleDrawnRectangle(pageIndex: Int, rect: CGRect, piece: Piece) {
        guard surface == .edit else { return }
        let bounds = SegmentBounds(pageIndex: pageIndex, rect: rect)

        if let extendingId = state.activeExtensionSegmentId,
           var segment = state.segment(for: extendingId),
           segment.kind == .atomic {
            segment.bounds.append(bounds)
            segment.name = OCRService.nameForBounds(segment.bounds,
                                                    in: piece,
                                                    fallbackIndex: fallbackSegmentIndex)
            if let (bs, be) = OCRService.barRange(for: segment.bounds, in: piece) {
                segment.barStart = bs
                segment.barEnd = be
            }
            state.updateSegment(segment)
            state.lastDrawnAction = .extended(segmentId: segment.id,
                                              regionIndex: segment.bounds.count - 1)
            state.activeExtensionSegmentId = nil
            return
        }

        let target = piece.targetTempo ?? 120
        let startingTempo = piece.targetTempo != nil ? max(40, target / 2) : 60
        let name = OCRService.nameForBounds([bounds], in: piece, fallbackIndex: fallbackSegmentIndex)
        let detectedRange = OCRService.barRange(for: [bounds], in: piece)
        fallbackSegmentIndex += 1

        var segment = Segment(
            pieceId: piece.id,
            bounds: [bounds],
            name: name,
            targetTempo: startingTempo,
            finalTargetTempo: piece.targetTempo,
            currentTempo: startingTempo,
            createdAt: Date()
        )
        if let (bs, be) = detectedRange {
            segment.barStart = bs
            segment.barEnd = be
        }
        state.addSegment(segment)
        state.lastDrawnAction = .created(segmentId: segment.id)
        state.activeExtensionSegmentId = nil
    }
}
