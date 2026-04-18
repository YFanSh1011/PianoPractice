import SwiftUI

/// Review surface for a past session. Renders a module-banded timeline
/// against the audio recording's duration and lets the user tap a band to
/// play that module's slice. Audio is optional — if the recording was
/// deleted or never taken, the module breakdown is still shown read-only.
struct SessionReviewView: View {
    @Bindable var state: AppState
    let sessionId: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var player = AudioPlaybackService()
    @State private var continuePastModule = false
    @State private var activeModuleId: UUID?
    @State private var showDeleteConfirm = false

    private var session: Session? { state.session(for: sessionId) }
    private var recording: AudioRecording? { session?.audioRecording }
    private var modules: [SessionModule] { state.modules(for: sessionId) }
    private var piece: Piece? {
        guard let session else { return nil }
        return state.piece(for: session.pieceId)
    }

    private var audioURL: URL { AudioRecording.fileURL(for: sessionId) }

    private var hasAudio: Bool {
        AudioRecording.fileExists(for: sessionId, recording: recording)
    }

    private var recordingDuration: Double {
        recording?.durationSeconds ?? 0
    }

    private var recordingStart: Date? {
        recording?.startedAt
    }

    /// Total time the UI represents — recording duration if we have one,
    /// otherwise session duration (so modules still display on the strip
    /// when audio is gone).
    private var timelineDuration: Double {
        if recordingDuration > 0 { return recordingDuration }
        if let session, let d = session.durationSeconds { return Double(d) }
        return 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if hasAudio {
                        timelineStrip
                        transportBlock
                    } else if recording?.endReason == .userDeleted {
                        deletedCaption
                        readOnlyTimeline
                    } else {
                        readOnlyTimeline
                    }
                    moduleListBlock
                }
                .padding()
            }
            .navigationTitle("Session review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        player.stop()
                        dismiss()
                    }
                }
                if hasAudio {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("Delete recording", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .onAppear {
                if hasAudio {
                    player.load(url: audioURL)
                }
            }
            .onDisappear { player.stop() }
            .confirmationDialog("Delete this audio recording?",
                                isPresented: $showDeleteConfirm,
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    player.stop()
                    state.deleteAudio(for: sessionId)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Practice data (attempts, tempos, duration) will be kept.")
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let piece {
                Text(piece.name).font(.title3.bold())
            }
            if let started = session?.startedAt {
                Text(dateString(started)).foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                Label("Duration: \(formatDuration(timelineDuration))",
                      systemImage: "clock")
                    .font(.subheadline.monospacedDigit())
                if let reason = recording?.endReason, reason != .sessionEnded, reason != .userDeleted {
                    Label(endReasonDescription(reason),
                          systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Timeline strip

    private var timelineStrip: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.secondarySystemBackground))

                HStack(spacing: 1) {
                    ForEach(moduleBands, id: \.module.id) { band in
                        moduleBand(band: band, totalWidth: geo.size.width)
                    }
                    if tailAfterRecording > 0 {
                        Rectangle()
                            .fill(Color(.tertiarySystemBackground))
                            .overlay(
                                Text("No audio")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            )
                            .frame(width: max(2, geo.size.width * CGFloat(tailAfterRecording / max(1, timelineDuration))))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))

                // Current playback head
                if hasAudio, player.duration > 0 {
                    let frac = min(1, max(0, player.currentTime / player.duration))
                    Rectangle()
                        .fill(Color.primary.opacity(0.7))
                        .frame(width: 2)
                        .offset(x: geo.size.width * frac)
                }
            }
        }
        .frame(height: 44)
    }

    private func moduleBand(band: ModuleBand, totalWidth: CGFloat) -> some View {
        let total = max(1, timelineDuration)
        let widthFrac = band.durationInAudio / total
        return Rectangle()
            .fill(band.module.kind.bandColor)
            .overlay(
                Text(bandLabel(band: band))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5),
                alignment: .leading
            )
            .frame(width: max(4, totalWidth * CGFloat(widthFrac)))
            .onTapGesture { playModule(band.module) }
    }

    private func bandLabel(band: ModuleBand) -> String {
        let label = band.module.kind.shortLabel
        if band.durationInAudio >= 30 {
            return "\(label) · \(formatDuration(band.durationInAudio))"
        }
        return label
    }

    // MARK: - Module list

    private var moduleListBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Modules")
                .font(.headline)
            ForEach(moduleBands, id: \.module.id) { band in
                moduleRow(band: band)
            }
        }
    }

    private func moduleRow(band: ModuleBand) -> some View {
        let isActive = band.module.id == activeModuleId
        return HStack(spacing: 12) {
            Circle()
                .fill(band.module.kind.bandColor)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(band.module.kind.label)
                    .font(.subheadline.weight(.medium))
                Text("Starts \(formatDuration(band.offset)) · \(formatDuration(band.durationInAudio))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if hasAudio {
                Button {
                    playModule(band.module)
                } label: {
                    Image(systemName: isActive && player.state == .playing
                          ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isActive ? Color.accentColor.opacity(0.1) : Color(.secondarySystemBackground))
        )
    }

    // MARK: - Transport

    private var transportBlock: some View {
        VStack(spacing: 8) {
            HStack(spacing: 20) {
                Button { player.stop(); activeModuleId = nil } label: {
                    Image(systemName: "stop.fill").font(.title2)
                }
                .buttonStyle(.plain)

                Button { togglePlayPause() } label: {
                    Image(systemName: player.state == .playing
                          ? "pause.circle.fill"
                          : "play.circle.fill")
                        .font(.largeTitle)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)

                Spacer()

                Text("\(formatDuration(player.currentTime)) / \(formatDuration(player.duration))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Toggle("Continue past module boundary", isOn: $continuePastModule)
                .font(.caption)
                .onChange(of: continuePastModule) { _, _ in
                    // If toggled on mid-playback, clear the slice end so the
                    // player keeps going. Toggling off takes effect on the
                    // next module play.
                    if continuePastModule {
                        // No public API to clear sliceEnd in-flight; cheapest
                        // thing is to resume with nil end from current time.
                        if player.state == .playing {
                            let t = player.currentTime
                            player.stop()
                            player.play(from: t, until: nil)
                        }
                    }
                }
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func togglePlayPause() {
        switch player.state {
        case .playing: player.pause()
        case .paused: player.resume()
        case .idle:
            // Play from the head of the recording.
            player.play(from: 0, until: continuePastModule ? nil : firstBandEnd())
            activeModuleId = moduleBands.first?.module.id
        }
    }

    private func firstBandEnd() -> TimeInterval? {
        guard let first = moduleBands.first else { return nil }
        return first.offset + first.durationInAudio
    }

    private func playModule(_ module: SessionModule) {
        guard hasAudio else { return }
        guard let band = moduleBands.first(where: { $0.module.id == module.id }) else { return }
        let end: TimeInterval? = continuePastModule ? nil : band.offset + band.durationInAudio
        player.play(from: band.offset, until: end)
        activeModuleId = module.id
    }

    // MARK: - Read-only / deleted states

    private var readOnlyTimeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Timeline")
                .font(.headline)
            HStack(spacing: 1) {
                ForEach(moduleBands, id: \.module.id) { band in
                    Rectangle()
                        .fill(band.module.kind.bandColor)
                        .frame(height: 28)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    private var deletedCaption: some View {
        Label("Audio deleted. Practice data is still here.",
              systemImage: "trash")
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Helpers

    private struct ModuleBand {
        let module: SessionModule
        /// Offset from start of audio (or session) in seconds.
        let offset: TimeInterval
        /// Duration within the audio timeline — capped if module overran a
        /// partial recording.
        let durationInAudio: TimeInterval
    }

    private var moduleBands: [ModuleBand] {
        guard !modules.isEmpty else { return [] }
        let anchor: Date = recordingStart ?? session?.startedAt ?? modules[0].startedAt
        let recordingEnd: Date? = {
            guard let rec = recording, rec.durationSeconds > 0 else { return nil }
            return rec.startedAt.addingTimeInterval(rec.durationSeconds)
        }()
        var bands: [ModuleBand] = []
        for module in modules {
            let moduleStart = module.startedAt
            let moduleEnd = module.endedAt ?? session?.endedAt ?? Date()
            // Clip to recording bounds if applicable.
            let clippedEnd = recordingEnd.map { min($0, moduleEnd) } ?? moduleEnd
            guard clippedEnd > moduleStart else { continue }
            let offset = max(0, moduleStart.timeIntervalSince(anchor))
            let duration = clippedEnd.timeIntervalSince(moduleStart)
            if duration <= 0 { continue }
            bands.append(ModuleBand(module: module,
                                     offset: offset,
                                     durationInAudio: duration))
        }
        return bands
    }

    private var tailAfterRecording: Double {
        guard let session, let recording else { return 0 }
        guard let sessionEnd = session.endedAt else { return 0 }
        let recordingEnd = recording.startedAt.addingTimeInterval(recording.durationSeconds)
        let tail = sessionEnd.timeIntervalSince(recordingEnd)
        return max(0, tail)
    }

    private func endReasonDescription(_ reason: RecordingEndReason) -> String {
        switch reason {
        case .appBackgrounded: return "Recording ended — app backgrounded"
        case .interrupted: return "Recording ended — interrupted"
        case .storageLow: return "Recording ended — low storage"
        case .userDeleted, .sessionEnded: return ""
        }
    }

    private func dateString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: d)
    }

    private func formatDuration(_ secs: TimeInterval) -> String {
        let total = Int(secs)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}

private extension ModuleKind {
    var bandColor: Color {
        switch self {
        case .guidedPractice: return .blue
        case .freePractice: return .green
        case .segmentation: return .orange
        case .runThrough: return .purple
        }
    }
}
