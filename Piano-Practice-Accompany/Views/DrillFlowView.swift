import SwiftUI

struct DrillFlowView: View {
    @Bindable var state: AppState
    @State private var showingSummary: SessionSummaryData?
    @State private var showEndConfirm = false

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
                        showEndConfirm = true
                    }
                )
                .id(drill.segmentId)
            } else if let summary = showingSummary {
                SessionSummaryView(state: state, data: summary) {
                    showingSummary = nil
                    state.currentSession = nil
                }
            } else {
                ProgressView()
            }
        }
        .confirmationDialog("End the session?",
                            isPresented: $showEndConfirm,
                            titleVisibility: .visible) {
            Button("End session", role: .destructive) {
                finishSession()
            }
            Button("Continue", role: .cancel) {}
        }
    }

    private func handleAttemptFinished(attempt: Attempt) {
        guard var segment = state.segment(for: attempt.segmentId),
              let piece = state.piece(for: segment.pieceId) else { return }
        state.addAttempt(attempt)
        segment = RecommendationEngine.applyTempoProgression(segment: segment, attempt: attempt, piece: piece)
        segment = RecommendationEngine.maybeDemoteMaintenance(segment: segment, attempt: attempt)
        state.updateSegment(segment)
        // Re-check maintenance promotion using updated attempts.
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
            finishSession()
        }
    }

    private func finishSession() {
        guard var session = state.currentSession else {
            state.currentDrill = nil
            state.currentSession = nil
            return
        }
        session.endedAt = Date()
        state.updateSession(session)

        let sessionAttempts = state.attemptsInSession(session.id)
        let segmentIds = Set(sessionAttempts.map { $0.segmentId })
        let summary = SessionSummaryData(
            durationSeconds: session.durationSeconds ?? 0,
            segmentsPracticed: segmentIds.count,
            attempts: sessionAttempts.count
        )
        state.currentDrill = nil
        state.drillQueue = []
        state.drillIndex = 0
        showingSummary = summary
    }
}

struct SessionSummaryData {
    let durationSeconds: Int
    let segmentsPracticed: Int
    let attempts: Int
}

struct SessionSummaryView: View {
    @Bindable var state: AppState
    let data: SessionSummaryData
    let onDismiss: () -> Void

    private var durationString: String {
        let m = data.durationSeconds / 60
        let s = data.durationSeconds % 60
        if m > 0 { return "\(m)m \(s)s" }
        return "\(s)s"
    }

    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            Text("Session complete")
                .font(.largeTitle.bold())
            VStack(spacing: 8) {
                Label("Duration: \(durationString)", systemImage: "clock")
                Label("Segments practiced: \(data.segmentsPracticed)", systemImage: "rectangle.stack")
                Label("Attempts: \(data.attempts)", systemImage: "number")
            }
            .font(.title3)
            Button {
                onDismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

extension Array {
    subscript (safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
