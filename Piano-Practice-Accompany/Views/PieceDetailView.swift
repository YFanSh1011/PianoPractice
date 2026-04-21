import SwiftUI
import PDFKit

/// Unified piece detail view. Dashboard is the only "home" surface; the
/// old Piece browse/edit mode is folded in as a local drawing toggle on
/// the PDF. Session state comes from `state.surface(for:)` and adds the
/// session indicator + recording indicator to the toolbar.
struct PieceDetailView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    @State private var selectedSegmentId: UUID?
    @State private var isAddingSegments: Bool = false
    @State private var showStartSession = false
    @State private var showSessionControls = false
    @State private var showSegmentationReturnPrompt = false
    @State private var showDeleteConfirm = false
    @State private var showMetaEditor = false
    @State private var fallbackSegmentIndex: Int = 1

    private var piece: Piece? { state.piece(for: pieceId) }
    private var segments: [Segment] { state.segments(for: pieceId) }

    private var sortedTopLevelSegments: [Segment] {
        let children = state.childrenOfMergedSegments(pieceId: pieceId)
        let filtered = segments.filter { !children.contains($0.id) }
        return GeometricSort.sort(filtered, all: segments)
    }

    private var surface: PieceSurface { state.surface(for: pieceId) }

    private var sessionActiveForThisPiece: Bool {
        state.currentSession?.pieceId == pieceId
    }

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
                exitAddingIfNeeded()
                state.selectedPieceId = nil
            } label: {
                Label("Library", systemImage: "chevron.backward")
            }
        }
        ToolbarItem(placement: .principal) {
            Text(piece?.name ?? "")
                .font(PPFont.title)
                .foregroundStyle(Color.ppInk)
                .lineLimit(1)
        }
        ToolbarItem(placement: .topBarTrailing) {
            addSegmentToolbarButton
        }
        ToolbarItem(placement: .topBarTrailing) {
            if sessionActiveForThisPiece {
                HStack(spacing: 8) {
                    RecordingIndicator(state: state)
                    SessionIndicatorView(state: state) { showSessionControls = true }
                }
            } else {
                Button {
                    showStartSession = true
                } label: {
                    Label("Start practice", systemImage: "play.fill")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(.ppAccent)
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

    @ViewBuilder
    private var addSegmentToolbarButton: some View {
        if isAddingSegments {
            Button {
                exitAddingMode()
            } label: {
                Label("Done adding", systemImage: "checkmark")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.green)
        } else {
            Button {
                enterAddingMode()
            } label: {
                Label("Add segment", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    // MARK: - Left pane

    private func leftPane(piece: Piece) -> some View {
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
            .background(Color.ppPaper2)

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
        if segments.isEmpty {
            emptyRightPane
        } else if selectedSegmentId == nil {
            // No section selected — show piece config + sections list,
            // prompting the user to pick one.
            DashboardPanelView(
                state: state,
                piece: piece,
                surface: surface,
                selectedSegmentId: $selectedSegmentId,
                onAddRegion: {
                    isAddingSegments = true
                }
            )
        } else {
            // A section is selected — show the full editable SegmentPanelView
            // up top, and underneath it a small sections list + past-sessions
            // so the user can switch to another section quickly.
            selectedSegmentView(piece: piece)
        }
    }

    private func selectedSegmentView(piece: Piece) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Editing section").ppSectionLabel()
                    Spacer()
                    Button {
                        selectedSegmentId = nil
                    } label: {
                        Label("Piece info", systemImage: "chevron.left")
                            .font(PPFont.ui(12, weight: .medium))
                            .foregroundStyle(Color.ppAccent)
                    }
                    .buttonStyle(.plain)
                }
                if let selected = selectedSegment {
                    SegmentPanelView(
                        state: state,
                        segmentId: selected.id,
                        surface: surface,
                        onAddRegion: {
                            isAddingSegments = true
                        },
                        onDeleted: {
                            // Pick the nearest remaining segment, or clear.
                            let remaining = GeometricSort.sortedForDisplay(
                                pieceSegments: state.segments(for: pieceId)
                            )
                            selectedSegmentId = remaining.first?.id
                        }
                    )
                }
                compactSectionsBlock
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
    }

    private var compactSectionsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("All sections · \(sortedTopLevelSegments.count)").ppSectionLabel()
            VStack(spacing: 2) {
                ForEach(sortedTopLevelSegments) { segment in
                    SegmentRowView(
                        segment: segment,
                        isChild: state.childrenOfMergedSegments(pieceId: pieceId).contains(segment.id),
                        piece: piece!,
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

    private var emptyRightPane: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let piece {
                    PieceConfigView(state: state, pieceId: piece.id)
                }
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.dashed")
                        .font(.system(size: 36))
                        .foregroundStyle(Color.ppTert)
                    Text("No sections yet")
                        .font(PPFont.bodyStrong)
                        .foregroundStyle(Color.ppInk)
                    Text("Tap + Add section and draw a region on the score.")
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                    PPButton("+ Add section", style: .accent, size: .md) {
                        enterAddingMode()
                    }
                    .padding(.top, 6)
                }
                .padding(.vertical, 30)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
        }
    }

    // MARK: - Drawing banner + toast

    private var addBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: state.activeExtensionSegmentId == nil
                  ? "rectangle.dashed"
                  : "plus.rectangle.on.rectangle")
            VStack(alignment: .leading, spacing: 2) {
                Text(state.activeExtensionSegmentId == nil
                     ? "Draw sections on the score"
                     : extendingBannerText)
                    .font(PPFont.bodyStrong)
                Text(state.activeExtensionSegmentId == nil
                     ? "One finger draws · two fingers pan · pinch to zoom"
                     : "Draw the next region for this section.")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            }
            Spacer()
            PPButton("Done", style: .primary, size: .sm) {
                exitAddingMode()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
        .ppShadowSm()
    }

    private var extendingBannerText: String {
        guard let id = state.activeExtensionSegmentId,
              let name = state.segment(for: id)?.name else {
            return "Extending a section"
        }
        return "Extending \(name)"
    }

    private func lastDrawnToast(action: LastDrawnAction) -> some View {
        let segment = state.segment(for: action.segmentId)
        let verb: String = {
            switch action {
            case .created: return "New section"
            case .extended: return "Added region to"
            }
        }()
        return HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.ppClean)
            VStack(alignment: .leading, spacing: 2) {
                Text(verb).ppSectionLabel()
                Text(segment?.name ?? "(removed)")
                    .font(PPFont.bodyStrong)
            }
            Spacer()
            PPButton("Undo", style: .default, size: .sm) {
                undoLastDrawnAction(action: action)
            }
            PPButton(.accent, size: .sm) {
                state.activeExtensionSegmentId = action.segmentId
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                    Text("Add region")
                }
            }
            .disabled(segment == nil || segment?.kind == .merged || state.activeExtensionSegmentId == action.segmentId)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
        .ppShadowSm()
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

    // MARK: - Mode transitions

    private func enterAddingMode() {
        // During an active session, switch the session module to
        // `.segmentation` so the session timeline records it correctly.
        if sessionActiveForThisPiece, state.currentModule?.kind != .segmentation {
            state.segmentationReturnKind = state.currentModule?.kind
            state.switchModule(to: .segmentation)
        }
        state.segmentationModeActive = true
        isAddingSegments = true
    }

    private func exitAddingMode() {
        isAddingSegments = false
        state.segmentationModeActive = false
        state.activeExtensionSegmentId = nil
        if let action = state.lastDrawnAction {
            selectedSegmentId = action.segmentId
        }
        state.lastDrawnAction = nil
        if sessionActiveForThisPiece, state.currentModule?.kind == .segmentation {
            showSegmentationReturnPrompt = true
        }
    }

    private func exitAddingIfNeeded() {
        if isAddingSegments { exitAddingMode() }
    }

    private func autoStopMessage(for reason: RecordingEndReason?) -> String {
        switch reason {
        case .appBackgrounded: return "Audio recording ended because the app was backgrounded. The session continues."
        case .interrupted: return "Audio recording ended due to an audio interruption. The session continues."
        case .storageLow: return "Audio recording ended — not enough free space. The session continues."
        default: return ""
        }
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
