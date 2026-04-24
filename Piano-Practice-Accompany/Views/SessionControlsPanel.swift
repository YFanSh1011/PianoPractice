import SwiftUI

/// Bottom sheet shown when the user taps the session indicator. Offers
/// module switching and End-session per §4.3 of the session-model addendum.
struct SessionControlsPanel: View {
    @Bindable var state: AppState
    let onDismiss: () -> Void
    @State private var showEndConfirm = false
    private let metronome: MetronomeSettings = .shared

    private var session: Session? { state.currentSession }
    private var module: SessionModule? { state.currentModule }

    private var moduleStartedString: String {
        guard let started = module?.startedAt else { return "—" }
        let secs = Int(Date().timeIntervalSince(started))
        let m = secs / 60
        let s = secs % 60
        return "\(m)m \(s)s ago"
    }

    private var sessionDurationString: String {
        guard let started = session?.startedAt else { return "—" }
        let secs = Int(Date().timeIntervalSince(started))
        let m = secs / 60
        let s = secs % 60
        return "\(m)m \(s)s"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    currentStateCard
                    if session != nil {
                        metronomeVolumeSection
                    }
                    switchModuleSection
                    endSessionButton
                }
                .padding()
            }
            .navigationTitle("Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .confirmationDialog("End this session?",
                            isPresented: $showEndConfirm,
                            titleVisibility: .visible) {
            Button("End session", role: .destructive) {
                endSession()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let session, let piece = state.piece(for: session.pieceId) {
                Text("\(state.modules(for: session.id).count) modules of \(piece.name) · \(sessionDurationString)")
            }
        }
    }

    private var currentStateCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let module {
                HStack(spacing: 8) {
                    Image(systemName: module.kind.systemImage)
                        .foregroundStyle(Color.accentColor)
                    Text(module.kind.label)
                        .font(.headline)
                }
                Text("Started \(moduleStartedString)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            Text("Session: \(sessionDurationString)")
                .font(.subheadline.monospacedDigit())
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var isRecordingCapped: Bool {
        state.audioRecorder.isRecording
            && metronome.volume > MetronomeService.recordingCap
    }

    private var metronomeVolumeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Metronome volume")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Image(systemName: "speaker.fill")
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { Double(metronome.volume) },
                        set: { metronome.volume = Float(max(0, min(1, $0))) }
                    ),
                    in: 0...1
                )
                Image(systemName: "speaker.wave.3.fill")
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            if isRecordingCapped {
                Text("Recording-capped — metronome quieter while recording")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }
        }
    }

    private var switchModuleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Switch module")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 8) {
                ForEach(ModuleKind.allCases) { kind in
                    moduleSwitchRow(kind: kind)
                }
            }
        }
    }

    private func moduleSwitchRow(kind: ModuleKind) -> some View {
        let isCurrent = module?.kind == kind
        return Button {
            guard !isCurrent else { return }
            switchTo(kind)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: kind.systemImage)
                    .frame(width: 32)
                    .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                Text(kind.label)
                    .font(.body)
                    .foregroundStyle(isCurrent ? .secondary : .primary)
                Spacer()
                if isCurrent {
                    Text("Current")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.15))
                        .clipShape(Capsule())
                        .foregroundStyle(Color.accentColor)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(isCurrent)
    }

    private var endSessionButton: some View {
        Button(role: .destructive) {
            showEndConfirm = true
        } label: {
            Label("End session", systemImage: "stop.circle.fill")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .controlSize(.large)
    }

    private func switchTo(_ kind: ModuleKind) {
        state.switchModule(to: kind)
        switch kind {
        case .guidedPractice:
            startGuidedQueue()
        case .runThrough:
            state.activeCover = .runThrough
        case .segmentation:
            state.segmentationReturnKind = state.sessionModules
                .dropLast()
                .last(where: { $0.sessionId == state.currentSessionId })?
                .kind
            state.segmentationModeActive = true
            state.activeCover = nil
        case .freePractice:
            state.activeCover = nil
        }
        onDismiss()
    }

    private func startGuidedQueue() {
        guard let session = state.currentSession else { return }
        let rec = RecommendationEngine.recommendMore(
            for: session.pieceId,
            alreadyDrilledThisSession: attemptedSegmentIds(inSession: session.id),
            pieces: state.pieces,
            segments: state.segments,
            attempts: state.attempts
        )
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
        } else {
            // No segments to drill — bounce back out of guided.
            state.activeCover = nil
        }
    }

    private func attemptedSegmentIds(inSession id: UUID) -> Set<UUID> {
        Set(state.attemptsInSession(id).map { $0.segmentId })
    }

    private func endSession() {
        let sessionId = state.endSession()
        onDismiss()
        if let sessionId {
            state.activeCover = .summary(sessionId: sessionId)
        } else {
            state.activeCover = nil
        }
    }
}
