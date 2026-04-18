import SwiftUI

/// Full-screen cover shown while a guided-practice drill is in progress.
/// Dismisses back to the piece detail view via module-switch / end-session.
struct DrillFlowView: View {
    @Bindable var state: AppState
    @State private var showEndSessionConfirm = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if let drill = state.currentDrill,
               let segment = state.segment(for: drill.segmentId),
               let piece = state.piece(for: segment.pieceId) {
                DrillScreen(
                    state: state,
                    segment: segment,
                    piece: piece,
                    drill: drill,
                    onFinished: { attempt in
                        handleAttemptFinished(attempt: attempt)
                    },
                    onAbort: {
                        showEndSessionConfirm = true
                    }
                )
                .id(drill.segmentId)
            } else {
                ProgressView()
            }
        }
        .sheet(isPresented: $state.showEndOfRecsPrompt) {
            EndOfRecsPrompt(state: state)
                .presentationDetents([.medium])
        }
        .confirmationDialog("End the session?",
                            isPresented: $showEndSessionConfirm,
                            titleVisibility: .visible) {
            Button("End session", role: .destructive) {
                let id = state.endSession()
                state.activeCover = id.map { .summary(sessionId: $0) }
            }
            Button("Continue", role: .cancel) {}
        }
    }

    private func handleAttemptFinished(attempt: Attempt) {
        guard var segment = state.segment(for: attempt.segmentId),
              let piece = state.piece(for: segment.pieceId) else { return }
        state.addAttempt(attempt)
        segment = RecommendationEngine.applyTempoProgression(segment: segment,
                                                             attempt: attempt,
                                                             piece: piece)
        segment = RecommendationEngine.maybeDemoteMaintenance(segment: segment, attempt: attempt)
        state.updateSegment(segment)
        if let refreshed = state.segment(for: segment.id) {
            let promoted = RecommendationEngine.maybeTransitionToMaintenance(
                segment: refreshed,
                allAttempts: state.attempts,
                piece: piece
            )
            if promoted != refreshed {
                state.updateSegment(promoted)
            }
        }
        advance()
    }

    private func advance() {
        state.drillIndex += 1
        if state.drillIndex < state.drillQueue.count,
           let nextId = state.drillQueue[safe: state.drillIndex],
           let nextSegment = state.segment(for: nextId) {
            state.currentDrill = DrillState(
                segmentId: nextSegment.id,
                mode: nextSegment.defaultDrillMode,
                tempo: nextSegment.currentTempo
            )
        } else {
            // Queue exhausted — hand off to the end-of-recs prompt.
            state.currentDrill = nil
            state.drillQueue = []
            state.drillIndex = 0
            state.showEndOfRecsPrompt = true
        }
    }
}

// Small helper to safely index into an array.
extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
