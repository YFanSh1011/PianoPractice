import SwiftUI

/// Appears when the guided-practice drill queue is exhausted. Offers four
/// next steps per §4.5 of the session-model addendum. Does NOT auto-end
/// the session — that's an explicit choice.
struct EndOfRecsPrompt: View {
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss

    private var drilledThisSession: Int {
        guard let id = state.currentSessionId else { return 0 }
        return Set(state.attemptsInSession(id).map { $0.segmentId }).count
    }

    private var durationString: String {
        guard let module = state.currentModule else { return "" }
        let secs = Int(Date().timeIntervalSince(module.startedAt))
        let m = secs / 60
        return "\(m) min"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.green)
                    .padding(.top, 16)
                Text("Recommended segments complete")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text("You drilled \(drilledThisSession) segments in \(durationString).")
                    .foregroundStyle(.secondary)

                VStack(spacing: 10) {
                    action("More drills", systemImage: "arrow.triangle.2.circlepath", tint: .accentColor) {
                        moreDrills()
                    }
                    action("Free practice", systemImage: ModuleKind.freePractice.systemImage, tint: .accentColor) {
                        switchTo(.freePractice)
                    }
                    action("Run-through", systemImage: ModuleKind.runThrough.systemImage, tint: .accentColor) {
                        switchTo(.runThrough)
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
                .controlSize(.large)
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
                        tint: Color,
                        handler: @escaping () -> Void) -> some View {
        Button(action: handler) {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(tint)
    }

    private func moreDrills() {
        state.showEndOfRecsPrompt = false
        guard let session = state.currentSession else { return }
        let rec = RecommendationEngine.recommendMore(
            for: session.pieceId,
            alreadyDrilledThisSession: drilledSegmentIds(),
            pieces: state.pieces,
            segments: state.segments,
            attempts: state.attempts
        )
        let queue = rec.orderedSegmentIds
        if queue.isEmpty {
            // Nothing more to drill — bounce to controls panel instead.
            state.activeCover = nil
            return
        }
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

    private func switchTo(_ kind: ModuleKind) {
        state.showEndOfRecsPrompt = false
        state.switchModule(to: kind)
        switch kind {
        case .runThrough:
            state.activeCover = .runThrough
        case .freePractice:
            state.activeCover = nil
        case .segmentation:
            state.segmentationModeActive = true
            state.activeCover = nil
        case .guidedPractice:
            moreDrills()
        }
    }

    private func endSession() {
        state.showEndOfRecsPrompt = false
        let id = state.endSession()
        state.activeCover = id.map { .summary(sessionId: $0) }
    }

    private func drilledSegmentIds() -> Set<UUID> {
        guard let id = state.currentSessionId else { return [] }
        return Set(state.attemptsInSession(id).map { $0.segmentId })
    }
}
