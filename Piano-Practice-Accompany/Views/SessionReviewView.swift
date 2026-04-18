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
            ZStack {
                Color.ppBg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        if hasAudio {
                            transportCard
                            scrubByModuleBlock
                        } else if recording?.endReason == .userDeleted {
                            deletedCaption
                            readOnlyTimelineCard
                        } else {
                            readOnlyTimelineCard
                        }
                        moduleListBlock
                    }
                    .padding(24)
                }
            }
            .navigationTitle("Session review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    PPButton("Done", style: .primary, size: .sm) {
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
            Text("Session").ppSectionLabel()
            if let piece {
                Text(piece.name)
                    .font(PPFont.display(28, weight: .medium))
                    .foregroundStyle(Color.ppInk)
            }
            if let started = session?.startedAt {
                Text(dateString(started))
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            }
            HStack(spacing: 14) {
                Label("\(formatDuration(timelineDuration))", systemImage: "clock")
                    .font(PPFont.mono(12))
                    .foregroundStyle(Color.ppMuted)
                if let reason = recording?.endReason, reason != .sessionEnded, reason != .userDeleted {
                    Label(endReasonDescription(reason), systemImage: "exclamationmark.triangle")
                        .font(PPFont.small)
                        .foregroundStyle(.orange)
                }
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Timeline strip

    private func moduleBand(band: ModuleBandInfo, totalWidth: CGFloat) -> some View {
        let total = max(1, timelineDuration)
        let widthFrac = band.durationInAudio / total
        return Rectangle()
            .fill(band.module.kind.ppColor)
            .overlay(
                Text(bandLabel(band: band))
                    .font(PPFont.mono(11, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6),
                alignment: .leading
            )
            .frame(width: max(4, totalWidth * CGFloat(widthFrac)))
            .onTapGesture { playModule(band.module) }
    }

    private func bandLabel(band: ModuleBandInfo) -> String {
        let label = band.module.kind.shortLabel
        if band.durationInAudio >= 30 {
            return "\(label) · \(formatDuration(band.durationInAudio))"
        }
        return label
    }

    // MARK: - Module list

    private var moduleListBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Modules").ppSectionLabel()
            VStack(spacing: 8) {
                ForEach(moduleBands, id: \.module.id) { band in
                    moduleRow(band: band)
                }
            }
        }
    }

    private func moduleRow(band: ModuleBandInfo) -> some View {
        let isActive = band.module.id == activeModuleId
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(band.module.kind.ppColor)
                .frame(width: 4, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(band.module.kind.label)
                    .font(PPFont.bodyStrong)
                    .foregroundStyle(Color.ppInk)
                Text("Starts \(formatDuration(band.offset)) · \(formatDuration(band.durationInAudio))")
                    .font(PPFont.mono(11))
                    .foregroundStyle(Color.ppMuted)
            }
            Spacer()
            if hasAudio {
                Button { playModule(band.module) } label: {
                    Image(systemName: isActive && player.state == .playing
                          ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.ppAccent)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .fill(isActive ? Color.ppAccentWash : Color.ppPaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(isActive ? Color.ppAccentLine : Color.ppLine, lineWidth: 1)
        )
    }

    // MARK: - Transport

    private var transportCard: some View {
        Card {
            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    Button { togglePlayPause() } label: {
                        Image(systemName: player.state == .playing
                              ? "pause.fill" : "play.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 54, height: 54)
                            .background(Color.ppInk)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .ppShadowMd()

                    Text("\(formatDuration(player.currentTime)) / \(formatDuration(player.duration))")
                        .font(PPFont.mono(14, weight: .medium))
                        .foregroundStyle(Color.ppInk)

                    if let activeId = activeModuleId,
                       let m = modules.first(where: { $0.id == activeId }) {
                        Pill(m.kind.label, style: .module(m.kind))
                    }

                    Spacer()

                    Button { player.stop(); activeModuleId = nil } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.ppInk2)
                            .frame(width: 34, height: 34)
                            .background(Color.ppPaper2)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                timelineStripHiFi

                Toggle(isOn: $continuePastModule) {
                    Text("Continue past module boundary")
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppMuted)
                }
                .tint(.ppAccent)
                .onChange(of: continuePastModule) { _, _ in
                    if continuePastModule, player.state == .playing {
                        let t = player.currentTime
                        player.stop()
                        player.play(from: t, until: nil)
                    }
                }
            }
        }
    }

    private var timelineStripHiFi: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                HStack(spacing: 1) {
                    ForEach(moduleBands, id: \.module.id) { band in
                        moduleBand(band: band, totalWidth: geo.size.width)
                    }
                    if tailAfterRecording > 0 {
                        Rectangle()
                            .fill(Color.ppPaper2)
                            .overlay(
                                Text("No audio")
                                    .font(PPFont.mono(10))
                                    .foregroundStyle(Color.ppMuted)
                            )
                            .frame(width: max(2, geo.size.width * CGFloat(tailAfterRecording / max(1, timelineDuration))))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                if hasAudio, player.duration > 0 {
                    let frac = min(1, max(0, player.currentTime / player.duration))
                    Rectangle()
                        .fill(Color.ppInk)
                        .frame(width: 2)
                        .offset(x: geo.size.width * frac)
                }
            }
        }
        .frame(height: 36)
    }

    private var scrubByModuleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Scrub by module").ppSectionLabel()
            timelineStripHiFi
                .frame(height: 56)
        }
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

    private var readOnlyTimelineCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Timeline").ppSectionLabel()
                HStack(spacing: 1) {
                    ForEach(moduleBands, id: \.module.id) { band in
                        Rectangle()
                            .fill(band.module.kind.ppColor)
                            .frame(height: 28)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private var deletedCaption: some View {
        Label("Audio deleted. Practice data is still here.",
              systemImage: "trash")
            .font(PPFont.small)
            .foregroundStyle(Color.ppMuted)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Helpers

    private struct ModuleBandInfo {
        let module: SessionModule
        /// Offset from start of audio (or session) in seconds.
        let offset: TimeInterval
        /// Duration within the audio timeline — capped if module overran a
        /// partial recording.
        let durationInAudio: TimeInterval
    }

    private var moduleBands: [ModuleBandInfo] {
        guard !modules.isEmpty else { return [] }
        let anchor: Date = recordingStart ?? session?.startedAt ?? modules[0].startedAt
        let recordingEnd: Date? = {
            guard let rec = recording, rec.durationSeconds > 0 else { return nil }
            return rec.startedAt.addingTimeInterval(rec.durationSeconds)
        }()
        var bands: [ModuleBandInfo] = []
        for module in modules {
            let moduleStart = module.startedAt
            let moduleEnd = module.endedAt ?? session?.endedAt ?? Date()
            // Clip to recording bounds if applicable.
            let clippedEnd = recordingEnd.map { min($0, moduleEnd) } ?? moduleEnd
            guard clippedEnd > moduleStart else { continue }
            let offset = max(0, moduleStart.timeIntervalSince(anchor))
            let duration = clippedEnd.timeIntervalSince(moduleStart)
            if duration <= 0 { continue }
            bands.append(ModuleBandInfo(module: module,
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
