import SwiftUI
import PDFKit

struct PieceDetailView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    @State private var selectedSegmentId: UUID?
    @State private var editSheetSegmentId: UUID?
    @State private var isAddingSegments: Bool = false
    @State private var galleryRegionIndex: Int = 0
    @State private var showStartSession = false
    @State private var showSessionControls = false
    @State private var showSegmentationReturnPrompt = false
    @State private var showDeleteConfirm = false
    @State private var showMetaEditor = false
    @State private var fallbackSegmentIndex: Int = 1

    private var piece: Piece? { state.piece(for: pieceId) }
    private var segments: [Segment] { state.segments(for: pieceId) }
    private var sortedTopLevelSegments: [Segment] {
        // For the gallery, include merged segments but exclude their children
        // to avoid duplicates.
        let children = state.childrenOfMergedSegments(pieceId: pieceId)
        let filtered = segments.filter { !children.contains($0.id) }
        return GeometricSort.sort(filtered, all: segments)
    }

    private var surface: PieceSurface { state.surface(for: pieceId) }

    private var sessionActiveForThisPiece: Bool {
        state.currentSession?.pieceId == pieceId
    }

    /// In Piece surface, drawing is enabled only while the add sub-mode is
    /// active. Dashboard and Session have drawing off.
    private var drawingEnabled: Bool { surface == .piece && isAddingSegments }

    var body: some View {
        Group {
            if let piece {
                HStack(spacing: 0) {
                    leftPane(piece: piece)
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
                pieceToggleButton
            }
            ToolbarItem(placement: .topBarTrailing) {
                if sessionActiveForThisPiece {
                    HStack(spacing: 8) {
                        RecordingIndicator(state: state)
                        SessionIndicatorView(state: state) {
                            showSessionControls = true
                        }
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
        .alert("Recording stopped",
               isPresented: Binding(
                get: { state.pendingAudioAutoStopReason != nil },
                set: { newValue in if !newValue { state.pendingAudioAutoStopReason = nil } }
               )) {
            Button("OK", role: .cancel) {
                state.pendingAudioAutoStopReason = nil
            }
        } message: {
            Text(autoStopMessage(for: state.pendingAudioAutoStopReason))
        }
        .confirmationDialog("Delete this piece?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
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

    @ViewBuilder
    private var pieceToggleButton: some View {
        if surface == .piece {
            Button { exitPieceMode() } label: {
                Label("Done", systemImage: "checkmark")
            }
            .buttonStyle(.borderedProminent)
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

    @ViewBuilder
    private func pieceLeftPane(piece: Piece) -> some View {
        ZStack(alignment: .top) {
            if isAddingSegments {
                PDFReaderView(
                    pdfFilename: piece.pdfFilename,
                    segments: segments,
                    selectedSegmentId: selectedSegmentId,
                    drawingEnabled: true,
                    extendingSegmentId: state.activeExtensionSegmentId,
                    onTapSegment: { id in selectedSegmentId = id },
                    onRectangleDrawn: { pageIndex, rect in
                        handleDrawnRectangle(pageIndex: pageIndex, rect: rect, piece: piece)
                    }
                )
                .background(Color(.secondarySystemBackground))
                VStack(spacing: 10) {
                    addBanner
                    if let action = state.lastDrawnAction {
                        lastDrawnToast(action: action)
                    }
                }
                .padding(12)
            } else {
                segmentGallery(piece: piece)
            }
        }
    }

    // MARK: - Gallery

    @ViewBuilder
    private func segmentGallery(piece: Piece) -> some View {
        if sortedTopLevelSegments.isEmpty {
            VStack(spacing: 16) {
                Spacer()
                Image(systemName: "rectangle.dashed")
                    .font(.system(size: 48))
                    .foregroundStyle(.tertiary)
                Text("No segments yet")
                    .font(.headline)
                Text("Tap “Add segment” to draw your first region on the score.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
                Button {
                    isAddingSegments = true
                } label: {
                    Label("Add segment", systemImage: "plus")
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                galleryHeader(piece: piece)
                galleryContent(piece: piece)
                galleryDots
            }
        }
    }

    private func galleryHeader(piece: Piece) -> some View {
        HStack(spacing: 12) {
            Button {
                advance(by: -1)
            } label: {
                Image(systemName: "chevron.left.circle.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .disabled(galleryIndex <= 0)

            VStack(spacing: 2) {
                if let seg = currentGallerySegment {
                    Text(seg.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text("\(galleryIndex + 1) of \(sortedTopLevelSegments.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            Button {
                advance(by: 1)
            } label: {
                Image(systemName: "chevron.right.circle.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .disabled(galleryIndex >= sortedTopLevelSegments.count - 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .overlay(Divider(), alignment: .bottom)
    }

    @ViewBuilder
    private func galleryContent(piece: Piece) -> some View {
        if let seg = currentGallerySegment, !seg.bounds.isEmpty {
            let regionCount = seg.bounds.count
            let regionIdx = min(max(0, galleryRegionIndex), regionCount - 1)
            let bounds = seg.bounds[regionIdx]
            ZStack(alignment: .bottom) {
                FocusedPDFView(
                    pdfFilename: piece.pdfFilename,
                    pageIndex: bounds.pageIndex,
                    focusRect: bounds.rect
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.secondarySystemBackground))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30)
                        .onEnded { value in
                            // Drag inside a multi-region segment: horizontal
                            // swipe navigates regions first, falling through
                            // to segments only at the extremes.
                            if value.translation.width < -60 {
                                if regionIdx < regionCount - 1 {
                                    galleryRegionIndex = regionIdx + 1
                                } else {
                                    advance(by: 1)
                                }
                            } else if value.translation.width > 60 {
                                if regionIdx > 0 {
                                    galleryRegionIndex = regionIdx - 1
                                } else {
                                    advance(by: -1)
                                }
                            }
                        }
                )
                if regionCount > 1 {
                    regionSwitcher(seg: seg,
                                   regionIdx: regionIdx,
                                   regionCount: regionCount)
                        .padding(10)
                }
            }
        } else {
            Spacer()
        }
    }

    private func regionSwitcher(seg: Segment, regionIdx: Int, regionCount: Int) -> some View {
        HStack(spacing: 8) {
            Button {
                galleryRegionIndex = max(0, regionIdx - 1)
            } label: {
                Image(systemName: "chevron.left.circle.fill")
                    .font(.title3)
            }
            .buttonStyle(.plain)
            .disabled(regionIdx == 0)

            Text("Region \(regionIdx + 1) of \(regionCount) · page \(seg.bounds[regionIdx].pageIndex + 1)")
                .font(.caption.monospacedDigit())
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())

            Button {
                galleryRegionIndex = min(regionCount - 1, regionIdx + 1)
            } label: {
                Image(systemName: "chevron.right.circle.fill")
                    .font(.title3)
            }
            .buttonStyle(.plain)
            .disabled(regionIdx == regionCount - 1)
        }
    }

    private var galleryDots: some View {
        HStack(spacing: 6) {
            ForEach(Array(sortedTopLevelSegments.enumerated()), id: \.element.id) { index, _ in
                let isSelected = index == galleryIndex
                Circle()
                    .fill(isSelected ? Color.accentColor : Color(.tertiaryLabel))
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private var galleryIndex: Int {
        sortedTopLevelSegments.firstIndex { $0.id == selectedSegmentId } ?? 0
    }

    private var currentGallerySegment: Segment? {
        if sortedTopLevelSegments.indices.contains(galleryIndex) {
            return sortedTopLevelSegments[galleryIndex]
        }
        return sortedTopLevelSegments.first
    }

    private func advance(by delta: Int) {
        let count = sortedTopLevelSegments.count
        guard count > 0 else { return }
        let newIndex = max(0, min(count - 1, galleryIndex + delta))
        selectedSegmentId = sortedTopLevelSegments[newIndex].id
        galleryRegionIndex = 0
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
            case .piece:
                pieceRightPane(piece: piece)
            }
        }
    }

    private func dashboardRightPane(piece: Piece) -> some View {
        Group {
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
                        enterPieceMode()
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

    @ViewBuilder
    private func pieceRightPane(piece: Piece) -> some View {
        VStack(spacing: 0) {
            pieceModeHeader
            Divider()
            if isAddingSegments {
                addingHelpPane
            } else if let seg = currentGallerySegment {
                SegmentConfigView(
                    state: state,
                    segmentId: seg.id,
                    onAddRegion: {
                        isAddingSegments = true
                    },
                    onDeleted: {
                        // Pick the nearest neighbor, or nothing if empty.
                        if sortedTopLevelSegments.indices.contains(galleryIndex) {
                            selectedSegmentId = sortedTopLevelSegments[galleryIndex].id
                        } else if let last = sortedTopLevelSegments.last {
                            selectedSegmentId = last.id
                        } else {
                            selectedSegmentId = nil
                        }
                    }
                )
            } else {
                Spacer()
                Text("No segments yet").foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    private var pieceModeHeader: some View {
        HStack {
            Text("Piece")
                .font(.headline)
            Spacer()
            if isAddingSegments {
                Button {
                    exitAddingMode()
                } label: {
                    Label("Done adding", systemImage: "checkmark")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            } else {
                Button {
                    isAddingSegments = true
                } label: {
                    Label("Add segment", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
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

    // MARK: - Add-mode banner + toast (above the left pane)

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
        // If there are already segments, start in browse mode; empty piece
        // starts directly in add mode.
        isAddingSegments = sortedTopLevelSegments.isEmpty
        // Seed the selection so the gallery has something to show.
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

    private func exitAddingMode() {
        isAddingSegments = false
        state.activeExtensionSegmentId = nil
        // Keep lastDrawnAction so we can show it briefly if needed; it'll
        // be cleared next time the user enters adding mode or Piece mode.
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
