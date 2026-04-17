import SwiftUI
import PDFKit

struct PieceDetailView: View {
    @Bindable var state: AppState
    let pieceId: UUID

    @State private var selectedSegmentId: UUID?
    @State private var showRecommendation = false
    @State private var showDeleteConfirm = false
    @State private var showMetaEditor = false
    @State private var barBannerDismissed = false
    @State private var fallbackSegmentIndex: Int = 1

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
                Button {
                    showRecommendation = true
                } label: {
                    Label("Practice", systemImage: "play.fill")
                }
                .disabled(segments.isEmpty)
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
        .sheet(isPresented: $showRecommendation) {
            if let piece {
                SessionRecommendationView(state: state, piece: piece)
            }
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
        ZStack(alignment: .topLeading) {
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
                segmentationBanner
                    .padding(12)
            }
        }
    }

    private var segmentationBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "pencil.tip.crop.circle")
            Text(state.activeExtensionSegmentId == nil
                 ? "Draw segments — tap Done when finished"
                 : "Extending a segment — draw another region")
                .font(.subheadline)
            Spacer()
            Button {
                state.segmentationModeActive = false
                state.activeExtensionSegmentId = nil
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

    @ViewBuilder
    private func panelSide(piece: Piece) -> some View {
        VStack(spacing: 0) {
            if shouldShowTempoBanner(piece: piece) {
                tempoBanner(piece: piece)
            }
            segmentsList(piece: piece)
            Divider()
            Button {
                state.segmentationModeActive.toggle()
                if !state.segmentationModeActive {
                    state.activeExtensionSegmentId = nil
                }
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

        if let extendingId = state.activeExtensionSegmentId,
           var segment = state.segment(for: extendingId) {
            segment.bounds.append(bounds)
            segment.name = OCRService.nameForBounds(segment.bounds,
                                                    in: piece,
                                                    fallbackIndex: fallbackSegmentIndex)
            state.updateSegment(segment)
            return
        }

        let target = piece.targetTempo ?? 120
        let startingTempo = piece.targetTempo != nil ? max(40, target / 2) : 60
        let name = OCRService.nameForBounds([bounds], in: piece, fallbackIndex: fallbackSegmentIndex)
        fallbackSegmentIndex += 1

        let segment = Segment(
            pieceId: piece.id,
            bounds: [bounds],
            name: name,
            targetTempo: startingTempo,
            finalTargetTempo: piece.targetTempo,
            currentTempo: startingTempo,
            createdAt: Date()
        )
        state.addSegment(segment)
        state.activeExtensionSegmentId = segment.id
    }
}
