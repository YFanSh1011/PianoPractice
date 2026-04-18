import SwiftUI
import PDFKit

struct PieceDetailView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    @State private var selectedSegmentId: UUID?
    @State private var showStartSession = false
    @State private var showSessionControls = false
    @State private var showSegmentationReturnPrompt = false
    @State private var showDeleteConfirm = false
    @State private var showMetaEditor = false
    @State private var barBannerDismissed = false
    @State private var fallbackSegmentIndex: Int = 1

    private var sessionActiveForThisPiece: Bool {
        guard let session = state.currentSession else { return false }
        return session.pieceId == pieceId
    }

    private var piece: Piece? { state.piece(for: pieceId) }
    private var segments: [Segment] { state.segments(for: pieceId) }
    private var sortedSegments: [Segment] {
        GeometricSort.sortedForDisplay(pieceSegments: segments)
    }

    var body: some View {
        Group {
            if let piece {
                HStack(spacing: 0) {
                    pdfSide(piece: piece)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Divider()
                    panelSide(piece: piece)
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
                if sessionActiveForThisPiece {
                    SessionIndicatorView(state: state) {
                        showSessionControls = true
                    }
                } else {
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
            selectedSegmentId.flatMap { id in segments.first(where: { $0.id == id }) }
        }, set: { seg in
            selectedSegmentId = seg?.id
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
                state.deletePiece(id: id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All segments, attempts, and the PDF file will be removed.")
        }
    }

    private func pdfSide(piece: Piece) -> some View {
        ZStack(alignment: .top) {
            PDFReaderView(
                pdfFilename: piece.pdfFilename,
                segments: segments,
                selectedSegmentId: selectedSegmentId,
                drawingEnabled: state.segmentationModeActive,
                extendingSegmentId: state.activeExtensionSegmentId,
                onTapSegment: { id in
                    selectedSegmentId = id
                },
                onRectangleDrawn: { pageIndex, rect in
                    handleDrawnRectangle(pageIndex: pageIndex, rect: rect, piece: piece)
                }
            )
            .background(Color(.secondarySystemBackground))

            if state.segmentationModeActive {
                VStack(spacing: 10) {
                    segmentationBanner
                    if let action = state.lastDrawnAction {
                        lastDrawnToast(action: action)
                    }
                }
                .padding(12)
            }
        }
    }

    private var segmentationBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: state.activeExtensionSegmentId == nil
                  ? "rectangle.dashed.badge.plus"
                  : "plus.rectangle.on.rectangle")
            VStack(alignment: .leading, spacing: 2) {
                Text(state.activeExtensionSegmentId == nil
                     ? "Each rectangle creates a new segment"
                     : extendingBannerText)
                    .font(.subheadline.weight(.medium))
                Text(state.activeExtensionSegmentId == nil
                     ? "Tap Done when finished. Use the toast below to extend the last segment."
                     : "Draw the next region for this segment.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                finishSegmentationMode()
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

    private func toggleSegmentationMode() {
        if state.segmentationModeActive {
            finishSegmentationMode()
        } else {
            // Entering segmentation. If a session is active and we're not
            // already in segmentation module, switch modules atomically.
            if sessionActiveForThisPiece, state.currentModule?.kind != .segmentation {
                state.segmentationReturnKind = state.currentModule?.kind
                state.switchModule(to: .segmentation)
            }
            state.segmentationModeActive = true
        }
    }

    private func finishSegmentationMode() {
        state.segmentationModeActive = false
        state.activeExtensionSegmentId = nil
        state.lastDrawnAction = nil
        // If this was a session-scoped segmentation module, prompt for the
        // next step. Otherwise it was ad-hoc editing outside a session.
        if sessionActiveForThisPiece, state.currentModule?.kind == .segmentation {
            showSegmentationReturnPrompt = true
        }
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

    @ViewBuilder
    private func panelSide(piece: Piece) -> some View {
        VStack(spacing: 0) {
            if shouldShowTempoBanner(piece: piece) {
                tempoBanner(piece: piece)
            }
            segmentsList(piece: piece)
            Divider()
            Button {
                toggleSegmentationMode()
            } label: {
                Label(state.segmentationModeActive ? "Done" : "Create segments",
                      systemImage: state.segmentationModeActive ? "checkmark" : "rectangle.dashed.badge.plus")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .padding(12)
        }
    }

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

    private func segmentsList(piece: Piece) -> some View {
        Group {
            if sortedSegments.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "rectangle.dashed")
                        .font(.system(size: 36))
                        .foregroundStyle(.tertiary)
                    Text("No segments yet")
                        .font(.headline)
                    Text("Tap \"Create segments\" and draw a rectangle around a passage.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(sortedSegments) { segment in
                        SegmentRowView(
                            segment: segment,
                            isChild: isChildOfMerged(segment),
                            piece: piece,
                            state: state,
                            onTap: { selectedSegmentId = segment.id }
                        )
                        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private func isChildOfMerged(_ segment: Segment) -> Bool {
        state.childrenOfMergedSegments(pieceId: pieceId).contains(segment.id)
    }

    private func handleDrawnRectangle(pageIndex: Int, rect: CGRect, piece: Piece) {
        guard state.segmentationModeActive else { return }
        let bounds = SegmentBounds(pageIndex: pageIndex, rect: rect)

        // If (and ONLY if) the user explicitly asked for an extension via the
        // toast, append to that segment. One extension per opt-in.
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

        // Default: new rectangle → new atomic segment.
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
