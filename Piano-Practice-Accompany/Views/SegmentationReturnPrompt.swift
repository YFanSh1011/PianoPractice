import SwiftUI

/// Appears after the user finishes segmentation mode mid-session. Offers to
/// resume the previous module or switch to a different one per §4.11 of the
/// session-model addendum.
struct SegmentationReturnPrompt: View {
    @Bindable var state: AppState
    let onDismiss: () -> Void

    private var returnKind: ModuleKind? { state.segmentationReturnKind }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.green)
                    .padding(.top, 20)
                Text("Segmentation done")
                    .font(.title3.bold())
                Text("Where to next?")
                    .foregroundStyle(.secondary)

                VStack(spacing: 10) {
                    if let returnKind {
                        action("Return to \(returnKind.label)",
                               systemImage: returnKind.systemImage) {
                            switchTo(returnKind)
                        }
                    }
                    if returnKind != .guidedPractice {
                        action("Start guided practice",
                               systemImage: ModuleKind.guidedPractice.systemImage) {
                            switchTo(.guidedPractice)
                        }
                    }
                    if returnKind != .freePractice {
                        action("Free practice",
                               systemImage: ModuleKind.freePractice.systemImage) {
                            switchTo(.freePractice)
                        }
                    }
                }
                .padding(.horizontal)

                Divider().padding(.vertical, 8)

                Button(role: .destructive) {
                    endSession()
                } label: {
                    Label("End session", systemImage: "stop.circle")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(.red)
                .padding(.horizontal)

                Spacer()
            }
            .padding()
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func action(_ title: String,
                        systemImage: String,
                        handler: @escaping () -> Void) -> some View {
        Button(action: handler) {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private func switchTo(_ kind: ModuleKind) {
        state.segmentationReturnKind = nil
        state.switchModule(to: kind)
        switch kind {
        case .guidedPractice:
            startGuidedQueue()
        case .runThrough:
            state.activeCover = .runThrough
        case .freePractice, .segmentation:
            state.activeCover = nil
        }
        onDismiss()
    }

    private func startGuidedQueue() {
        guard let session = state.currentSession else { return }
        let drilled = Set(state.attemptsInSession(session.id).map { $0.segmentId })
        let rec = drilled.isEmpty
            ? RecommendationEngine.recommend(for: session.pieceId,
                                             pieces: state.pieces,
                                             segments: state.segments)
            : RecommendationEngine.recommendMore(for: session.pieceId,
                                                 alreadyDrilledThisSession: drilled,
                                                 pieces: state.pieces,
                                                 segments: state.segments,
                                                 attempts: state.attempts)
        let queue = rec.orderedSegmentIds
        state.drillQueue = queue
        state.drillIndex = 0
        if let first = queue.first, let seg = state.segment(for: first) {
            let tempo = (first == rec.warmUpSegmentId)
                ? RecommendationEngine.warmUpTempo(for: seg)
                : seg.currentTempo
            state.currentDrill = DrillState(segmentId: seg.id,
                                            mode: seg.defaultDrillMode,
                                            tempo: tempo)
            state.activeCover = .drill
        }
    }

    private func endSession() {
        let id = state.endSession()
        onDismiss()
        state.activeCover = id.map { .summary(sessionId: $0) }
    }
}
