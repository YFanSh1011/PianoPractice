import SwiftUI
import PDFKit

struct PieceDetailView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    @State private var selectedSegmentId: UUID?
    @State private var editSheetSegmentId: UUID?
    @State private var isAddingSegments: Bool = false
    @State private var showStartSession = false
    @State private var showSessionControls = false
    @State private var showSegmentationReturnPrompt = false
    @State private var showDeleteConfirm = false
    @State private var showMetaEditor = false
    @State private var fallbackSegmentIndex: Int = 1

    private var piece: Piece? { state.piece(for: pieceId) }
    private var segments: [Segment] { state.segments(for: pieceId) }

    /// Top-level segments for display in lists — merged parents keep their
    /// children from appearing as separate rows.
    private var sortedTopLevelSegments: [Segment] {
        let children = state.childrenOfMergedSegments(pieceId: pieceId)
        let filtered = segments.filter { !children.contains($0.id) }
        return GeometricSort.sort(filtered, all: segments)
    }

    private var surface: PieceSurface { state.surface(for: pieceId) }

    private var sessionActiveForThisPiece: Bool {
        state.currentSession?.pieceId == pieceId
    }

    private var drawingEnabled: Bool { surface == .piece && isAddingSegments }

    private var selectedSegment: Segment? {
        guard let id = selectedSegmentId else { return nil }
        return state.segment(for: id)
    }

    var body: some View {
        Group {
            if let piece {
                HStack(spacing: 0) {
                    leftPane(piece: piece)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.ppPaper2)
                    Rectangle()
                        .frame(width: 1)
                        .foregroundStyle(Color.ppLine)
                    rightPane(piece: piece)
                        .frame(width: 380)
                        .background(Color.ppPaper)
                }
                .background(Color.ppBg)
            } else {
                ProgressView()
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar { toolbarContent }
        .sheet(isPresented: $showStartSession) {
            if let piece {
                StartSessionSheet(state: state, piece: piece)
            }
        }
        .sheet(isPresented: $showSessionControls) {
            SessionControlsPanel(state: state) { showSessionControls = false }
        }
        .sheet(isPresented: $showSegmentationReturnPrompt) {
            SegmentationReturnPrompt(state: state) { showSegmentationReturnPrompt = false }
                .presentationDetents([.medium])
        }
        .sheet(item: Binding(get: {
            editSheetSegmentId.flatMap { id in state.segment(for: id) }
        }, set: { seg in editSheetSegmentId = seg?.id })) { segment in
            SegmentDetailSheet(state: state, segmentId: segment.id)
        }
        .sheet(isPresented: $showMetaEditor) {
            if let piece {
                PieceMetaEditor(state: state, pieceId: piece.id)
            }
        }
        .alert("Recording stopped",
               isPresented: Binding(
                get: { state.pendingAudioAutoStopReason != nil },
                set: { if !$0 { state.pendingAudioAutoStopReason = nil } }
               )) {
            Button("OK", role: .cancel) { state.pendingAudioAutoStopReason = nil }
        } message: {
            Text(autoStopMessage(for: state.pendingAudioAutoStopReason))
        }
        .confirmationDialog("Delete this piece?",
                            isPresented: $showDeleteConfirm,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                let id = pieceId
                state.selectedPieceId = nil
                state.browsingPieceId = nil
                state.deletePiece(id: id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All segments, attempts, and the PDF file will be removed.")
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                if surface == .piece { exitPieceMode() }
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
            addSegmentToolbarButton
        }
        ToolbarItem(placement: .topBarTrailing) {
            pieceToggleButton
        }
        ToolbarItem(placement: .topBarTrailing) {
            if sessionActiveForThisPiece {
                HStack(spacing: 8) {
                    RecordingIndicator(state: state)
                    SessionIndicatorView(state: state) { showSessionControls = true }
                }
            } else if surface != .piece {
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

    /// The new prominent "+ Add segment" toolbar button, visible on
    /// Dashboard and Piece/Browse. Hidden in Add sub-mode (user is already
    /// drawing) — the banner's Done button exits that sub-mode.
    @ViewBuilder
    private var addSegmentToolbarButton: some View {
        if !(surface == .piece && isAddingSegments) {
            Button {
                enterAddSegmentMode()
            } label: {
                Label("Add segment", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    @ViewBuilder
    private var pieceToggleButton: some View {
        if surface == .piece {
            Button { exitPieceMode() } label: {
                Label("Done", systemImage: "checkmark")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        } else {
            Button { enterPieceMode() } label: {
                Label("Piece", systemImage: "rectangle.stack")
            }
        }
    }

    // MARK: - Left pane

    @ViewBuilder
    private func leftPane(piece: Piece) -> some View {
        switch surface {
        case .piece:
            pieceLeftPane(piece: piece)
        case .dashboard, .session:
            dashboardLeftPane(piece: piece)
        }
    }

    private func dashboardLeftPane(piece: Piece) -> some View {
        PDFReaderView(
            pdfFilename: piece.pdfFilename,
            segments: segments,
            selectedSegmentId: selectedSegmentId,
            drawingEnabled: false,
            extendingSegmentId: nil,
            onTapSegment: { id in selectedSegmentId = id },
            onRectangleDrawn: { _, _ in }
        )
        .background(Color(.secondarySystemBackground))
    }

    /// Piece mode's left pane: the full PDF with all sections highlighted.
    /// Tap a rectangle to select it (driving the right-pane config).
    /// When Add sub-mode is on, drawing is enabled and the banner overlays.
    @ViewBuilder
    private func pieceLeftPane(piece: Piece) -> some View {
        ZStack(alignment: .top) {
            PDFReaderView(
                pdfFilename: piece.pdfFilename,
                segments: segments,
                selectedSegmentId: selectedSegmentId,
                drawingEnabled: isAddingSegments,
                extendingSegmentId: state.activeExtensionSegmentId,
                onTapSegment: { id in selectedSegmentId = id },
                onRectangleDrawn: { pageIndex, rect in
                    handleDrawnRectangle(pageIndex: pageIndex, rect: rect, piece: piece)
                }
            )
            .background(Color(.secondarySystemBackground))

            if isAddingSegments {
                VStack(spacing: 10) {
                    addBanner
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
        switch surface {
        case .dashboard, .session:
            dashboardRightPane(piece: piece)
        case .piece:
            pieceRightPane(piece: piece)
        }
    }

    private func dashboardRightPane(piece: Piece) -> some View {
        Group {
            if segments.isEmpty {
                emptyDashboardState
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

    private var emptyDashboardState: some View {
        ScrollView {
            VStack(spacing: 14) {
                PieceConfigView(state: state, pieceId: pieceId)
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                VStack(spacing: 10) {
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
                        enterAddSegmentMode()
                    } label: {
                        Label("Add segments", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                }
                .padding(.vertical, 30)
            }
        }
    }

    @ViewBuilder
    private func pieceRightPane(piece: Piece) -> some View {
        VStack(spacing: 0) {
            if isAddingSegments {
                addingHelpPane
            } else {
                browseSectionsPane(piece: piece)
            }
        }
    }

    /// Piece/Browse right pane: a compact sections list at the top so the
    /// user can always switch, with the selected section's full editable
    /// config below. No segment selected → prompt + list only.
    private func browseSectionsPane(piece: Piece) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                sectionsListHeader
                sectionsList
                Divider()
                if let seg = selectedSegment {
                    SegmentConfigView(
                        state: state,
                        segmentId: seg.id,
                        onAddRegion: {
                            isAddingSegments = true
                        },
                        onDeleted: {
                            // Select the nearest neighbour, or nil if empty.
                            let remaining = sortedTopLevelSegments
                            if let next = remaining.first {
                                selectedSegmentId = next.id
                            } else {
                                selectedSegmentId = nil
                            }
                        }
                    )
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "hand.tap")
                            .font(.title2)
                            .foregroundStyle(.tertiary)
                        Text("Select a section on the score,")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("or tap + to add one.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
            }
        }
    }

    private var sectionsListHeader: some View {
        HStack {
            Text("Sections")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(sortedTopLevelSegments.count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var sectionsList: some View {
        if sortedTopLevelSegments.isEmpty {
            Text("No sections yet.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        } else if let piece {
            VStack(spacing: 4) {
                ForEach(sortedTopLevelSegments) { segment in
                    SegmentRowView(
                        segment: segment,
                        isChild: false,
                        piece: piece,
                        state: state,
                        isSelected: segment.id == selectedSegmentId,
                        onTap: { selectedSegmentId = segment.id }
                    )
                    .padding(.horizontal, 8)
                }
            }
            .padding(.bottom, 8)
        }
    }

    private var addingHelpPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Label("Drawing on score", systemImage: "rectangle.dashed")
                    .font(.subheadline.weight(.medium))
                Text("One finger to draw a rectangle · two fingers to pan · pinch to zoom.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Divider()

                if let action = state.lastDrawnAction,
                   let seg = state.segment(for: action.segmentId) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Most recent")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(seg.name).font(.headline)
                        Text(summaryFor(action: action))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 20)

                Button {
                    exitAddingMode()
                } label: {
                    Label("Done adding", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            .padding(14)
        }
    }

    private func summaryFor(action: LastDrawnAction) -> String {
        switch action {
        case .created: return "New segment"
        case .extended(_, let idx): return "Added region \(idx + 1)"
        }
    }

    // MARK: - Add-mode banner + toast

    private var addBanner: some View {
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
                exitAddingMode()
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

    private func enterPieceMode() {
        if sessionActiveForThisPiece, state.currentModule?.kind != .segmentation {
            state.segmentationReturnKind = state.currentModule?.kind
            state.switchModule(to: .segmentation)
        }
        state.browsingPieceId = pieceId
        state.segmentationModeActive = true
        // Don't auto-force add-mode — user entered Piece to browse. For
        // empty pieces we still default to add (nothing to browse).
        isAddingSegments = sortedTopLevelSegments.isEmpty
        if selectedSegmentId == nil, let first = sortedTopLevelSegments.first {
            selectedSegmentId = first.id
        }
    }

    private func exitPieceMode() {
        state.browsingPieceId = nil
        state.segmentationModeActive = false
        state.activeExtensionSegmentId = nil
        state.lastDrawnAction = nil
        isAddingSegments = false
        if sessionActiveForThisPiece, state.currentModule?.kind == .segmentation {
            showSegmentationReturnPrompt = true
        }
    }

    /// Invoked by the toolbar "+ Add segment" button. Enters Piece mode if
    /// we weren't there, then forces Add sub-mode on.
    private func enterAddSegmentMode() {
        if surface != .piece {
            enterPieceMode()
        }
        isAddingSegments = true
    }

    private func exitAddingMode() {
        isAddingSegments = false
        state.activeExtensionSegmentId = nil
        if let action = state.lastDrawnAction {
            selectedSegmentId = action.segmentId
        }
    }

    private func autoStopMessage(for reason: RecordingEndReason?) -> String {
        switch reason {
        case .appBackgrounded: return "Audio recording ended because the app was backgrounded. The session continues."
        case .interrupted: return "Audio recording ended due to an audio interruption. The session continues."
        case .storageLow: return "Audio recording ended — not enough free space. The session continues."
        default: return ""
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

    // MARK: - Draw handling

    private func handleDrawnRectangle(pageIndex: Int, rect: CGRect, piece: Piece) {
        guard isAddingSegments else { return }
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
            selectedSegmentId = segment.id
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
        selectedSegmentId = segment.id
    }
}
