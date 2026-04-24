import SwiftUI

/// Review surface for a past session. Renders a module-banded timeline
/// against the audio recording's duration and lets the user tap a band or
/// an attempt bookmark to seek, drag the scrubber to reposition, or toggle
/// transport. Audio is optional — if the recording was deleted or never
/// taken, the module breakdown is still shown read-only.
///
/// v1 upgrade (see resources/improvement-session-review-dashboard.md):
/// attempt bookmarks overlaid on the module band, draggable scrubber,
/// inline session summary, seek-and-respect-play-state on tap.
struct SessionReviewView: View {
    @Bindable var state: AppState
    let sessionId: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var player = AudioPlaybackService()
    @State private var continuePastModule = false
    @State private var activeModuleId: UUID?
    @State private var showDeleteConfirm = false

    /// True while the user is actively dragging the scrubber thumb. We
    /// keep playback running during a drag (matching standard audio apps)
    /// and only re-apply the slice-end boundary on release.
    @State private var isDragging = false
    @State private var dragTime: TimeInterval = 0

    /// Currently-selected attempt (tapped bookmark). When non-nil, the
    /// attempt detail card replaces the inline session summary. Clearing
    /// it returns to the summary view.
    @State private var selectedAttempt: Attempt?
    /// All attempts in the cluster the user tapped, in chronological
    /// order. Drives the next/prev chevrons on the detail card.
    @State private var selectedClusterAttempts: [Attempt] = []
    @State private var selectedClusterIndex: Int = 0
    /// True while the current player sliceEnd was set for an attempt
    /// (not a module band). "Continue past module boundary" is ignored
    /// in this mode — attempt slices are always bounded per spec §6.
    @State private var sliceIsAttemptScoped = false
    /// Transient toast message (e.g. "No audio for this attempt").
    @State private var toastMessage: String?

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

    /// The UI's time origin — anchor for computing x-offsets of modules
    /// AND attempt bookmarks.
    private var timelineAnchor: Date {
        if let rs = recordingStart { return rs }
        if let s = session?.startedAt { return s }
        if let first = modules.first { return first.startedAt }
        return Date()
    }

    /// The position (in timeline seconds) the scrubber should display.
    /// Tracks the live drag while dragging, player otherwise.
    private var scrubberTime: TimeInterval {
        isDragging ? dragTime : player.currentTime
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
                        if let selectedAttempt {
                            attemptDetailCard(selectedAttempt)
                        } else {
                            summaryCard
                        }
                        moduleListBlock
                    }
                    .padding(24)
                }
                toastOverlay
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

                    Text("\(formatDuration(scrubberTime)) / \(formatDuration(player.duration))")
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
                .onChange(of: continuePastModule) { _, newValue in
                    // Attempt slices are always bounded per spec §6 —
                    // the toggle doesn't apply while an attempt is
                    // selected. It still flips its visual state so the
                    // user can see their intent; it re-engages once
                    // they return to the summary.
                    if sliceIsAttemptScoped { return }
                    // Adjust the slice-end in place rather than
                    // restarting playback — avoids the reset-to-top race
                    // and preserves the user's current offset.
                    if newValue {
                        player.setSliceEnd(nil)
                    } else if let activeId = activeModuleId,
                              let band = moduleBands.first(where: { $0.module.id == activeId }) {
                        player.setSliceEnd(band.offset + band.durationInAudio)
                    }
                }
            }
        }
    }

    /// High-fidelity timeline strip. Layered from back to front:
    ///   1. Module bands (colored blocks) + tail-after-recording greyed.
    ///   2. Attempt bookmarks (overlaid on the band row, colored by
    ///      outcome, clustered if overlapping).
    ///   3. Scrubber thumb (vertical bar + drag target spanning full
    ///      height).
    private var timelineStripHiFi: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Band row.
                HStack(spacing: 1) {
                    ForEach(moduleBands, id: \.module.id) { band in
                        moduleBand(band: band, totalWidth: geo.size.width)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                // Don't fire during drag — DragGesture
                                // swallows the touch, but safeguard.
                                guard !isDragging else { return }
                                playModule(band.module)
                            }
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

                // Attempt bookmarks overlaid on the bands.
                if hasAudio, timelineDuration > 0 {
                    bookmarksOverlay(totalWidth: geo.size.width,
                                     stripHeight: geo.size.height)
                }

                // Scrubber playhead (visible bar).
                if hasAudio, player.duration > 0 {
                    let frac = min(1, max(0, scrubberTime / player.duration))
                    Rectangle()
                        .fill(Color.ppInk)
                        .frame(width: 2)
                        .offset(x: geo.size.width * frac)
                        .allowsHitTesting(false)
                }
            }
            // Drag gesture spans the full strip so the user can grab
            // anywhere to scrub. `minimumDistance: 0` so a tap-and-drag
            // immediately starts scrubbing.
            .contentShape(Rectangle())
            .gesture(scrubGesture(totalWidth: geo.size.width))
        }
        .frame(height: 36)
    }

    // MARK: - Attempt bookmarks

    /// Sits above the band row, below the scrubber bar. Renders colored
    /// dots at each attempt's x-offset; clusters overlapping dots into a
    /// single dot with a count badge.
    private func bookmarksOverlay(totalWidth: CGFloat, stripHeight: CGFloat) -> some View {
        let clusters = bookmarkClusters(totalWidth: totalWidth)
        return ZStack(alignment: .leading) {
            ForEach(clusters) { cluster in
                bookmarkDot(cluster: cluster, stripHeight: stripHeight)
                    .offset(x: cluster.xOffset - cluster.size / 2)
            }
        }
        .allowsHitTesting(!isDragging)
    }

    private func bookmarkDot(cluster: BookmarkCluster, stripHeight: CGFloat) -> some View {
        let fill = cluster.isInRecordedRange ? cluster.color : Color.ppTert
        let y = stripHeight / 2
        return ZStack {
            Circle()
                .fill(fill)
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.2)
                )
                .frame(width: cluster.size, height: cluster.size)
                .shadow(color: .black.opacity(0.18), radius: 1, y: 0.5)
            if cluster.count > 1 {
                Text("\(cluster.count)")
                    .font(PPFont.mono(9, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .position(x: cluster.size / 2, y: y)
        .frame(width: cluster.size, height: stripHeight)
        .onTapGesture {
            if cluster.isInRecordedRange {
                selectCluster(cluster)
            } else {
                showToast("No audio for this attempt")
            }
        }
    }

    /// A single bookmark dot — may represent multiple attempts.
    private struct BookmarkCluster: Identifiable {
        let id = UUID()
        /// X offset in points (center of the cluster).
        let xOffset: CGFloat
        /// Dot diameter. Bumps slightly when clustered.
        let size: CGFloat
        let color: Color
        let count: Int
        let firstAttempt: Attempt
        /// All attempts in this cluster, chronologically. Used to drive
        /// the next/prev chevrons on the detail card.
        let attempts: [Attempt]
        let isInRecordedRange: Bool
    }

    /// Projects each attempt to an x-offset in points, then clusters any
    /// that fall within ~8 px of each other into a single marker.
    private func bookmarkClusters(totalWidth: CGFloat) -> [BookmarkCluster] {
        let total = max(1, timelineDuration)
        let anchor = timelineAnchor
        let atts = state.attemptsInSession(sessionId)
            .sorted { $0.startedAt < $1.startedAt }
        guard !atts.isEmpty, totalWidth > 0 else { return [] }

        let recordingEnd: Date? = {
            guard let rec = recording, rec.durationSeconds > 0 else { return nil }
            return rec.startedAt.addingTimeInterval(rec.durationSeconds)
        }()

        let projected: [ProjectedBookmark] = atts.compactMap { a in
            let offset = a.startedAt.timeIntervalSince(anchor)
            guard offset >= 0 else { return nil }
            // Clamp so attempts that landed just past the timeline still
            // appear at the far edge rather than disappearing.
            let clamped = min(offset, total)
            let x = CGFloat(clamped / total) * totalWidth
            let inRecorded: Bool
            if let rec = recording, let end = recordingEnd {
                inRecorded = a.startedAt >= rec.startedAt && a.startedAt <= end
            } else {
                inRecorded = false
            }
            return ProjectedBookmark(attempt: a, offsetSec: offset, x: x, inRecorded: inRecorded)
        }

        guard !projected.isEmpty else { return [] }

        // Single-pass clustering: walk through sorted attempts and merge
        // any whose x is within `threshold` of the cluster's starting x.
        let threshold: CGFloat = 8
        var clusters: [BookmarkCluster] = []
        var current: [ProjectedBookmark] = []
        for p in projected {
            if let first = current.first, abs(p.x - first.x) <= threshold,
               first.inRecorded == p.inRecorded {
                current.append(p)
            } else {
                if !current.isEmpty { clusters.append(buildCluster(from: current)) }
                current = [p]
            }
        }
        if !current.isEmpty { clusters.append(buildCluster(from: current)) }
        return clusters
    }

    private func buildCluster(from members: [ProjectedBookmark]) -> BookmarkCluster {
        let first = members.first!
        let color = dominantColor(for: members.map { $0.attempt })
        let count = members.count
        let size: CGFloat = count > 1 ? 14 : 8
        return BookmarkCluster(
            xOffset: first.x,
            size: size,
            color: color,
            count: count,
            firstAttempt: first.attempt,
            attempts: members.map { $0.attempt },
            isInRecordedRange: first.inRecorded
        )
    }

    /// Internal helper: when a cluster has mixed outcomes, pick the most
    /// "rough-leaning" color as a visual warning (rough > mixed > clean
    /// > unrecorded). A single-attempt cluster just reflects its own
    /// outcome.
    private func dominantColor(for attempts: [Attempt]) -> Color {
        var hasRough = false, hasMixed = false, hasClean = false
        for a in attempts {
            switch outcomeCategory(for: a) {
            case .rough: hasRough = true
            case .mixed: hasMixed = true
            case .clean: hasClean = true
            case .none: break
            }
        }
        if hasRough { return .ppRough }
        if hasMixed { return .ppMixed }
        if hasClean { return .ppClean }
        return .ppTert
    }

    private enum OutcomeCategory { case clean, rough, mixed, none }

    private func outcomeCategory(for attempt: Attempt) -> OutcomeCategory {
        // time-mode attempts carry overallResult; rep-mode summarises via
        // cleanRate. Spec treats .clean/.solid as green, .rough/.roughOverall
        // as red, .mixed as amber, nil as grey.
        if let r = attempt.overallResult {
            switch r {
            case .clean, .solid:   return .clean
            case .rough, .roughOverall: return .rough
            case .mixed:           return .mixed
            }
        }
        if let reps = attempt.repResults, !reps.isEmpty {
            let clean = reps.filter { $0 == .clean }.count
            let frac = Double(clean) / Double(reps.count)
            if frac >= 0.8 { return .clean }
            if frac >= 0.4 { return .mixed }
            return .rough
        }
        return .none
    }

    // Intermediate value type the clustering helper can reason about.
    // Kept fileprivate so swift's generic-Any bridging above can cast.
    private struct ProjectedBookmark {
        let attempt: Attempt
        let offsetSec: TimeInterval
        let x: CGFloat
        let inRecorded: Bool
    }

    // MARK: - Scrub gesture

    private func scrubGesture(totalWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard hasAudio, player.duration > 0 else { return }
                if !isDragging {
                    isDragging = true
                    // Drag is explicit navigation — leave the attempt
                    // detail and return to module-scoped behavior.
                    selectedAttempt = nil
                    selectedClusterAttempts = []
                    selectedClusterIndex = 0
                    sliceIsAttemptScoped = false
                    // Stop enforcing the old slice-end while scrubbing;
                    // re-applied on release based on where we land.
                    player.setSliceEnd(nil)
                }
                let clampedX = max(0, min(totalWidth, value.location.x))
                let frac = totalWidth > 0 ? clampedX / totalWidth : 0
                let t = Double(frac) * player.duration
                dragTime = t
                // Live-seek so the user hears where they are while
                // dragging (matches standard audio-app scrubbing). The
                // AudioPlaybackService gate keeps the scrubber from
                // regressing to 0 as we seek.
                player.seek(to: t)
                updateActiveModule(forTime: t)
            }
            .onEnded { value in
                defer {
                    isDragging = false
                    dragTime = 0
                }
                guard hasAudio, player.duration > 0 else { return }
                let clampedX = max(0, min(totalWidth, value.location.x))
                let frac = totalWidth > 0 ? clampedX / totalWidth : 0
                let t = Double(frac) * player.duration
                // Re-apply the slice-end if the user hasn't opted to
                // continue past module boundaries.
                let slice: TimeInterval?
                if continuePastModule {
                    slice = nil
                } else if let band = moduleBands.first(where: { band in
                    t >= band.offset && t < band.offset + band.durationInAudio
                }) {
                    slice = band.offset + band.durationInAudio
                } else {
                    slice = nil
                }
                player.seek(to: t, slice: .some(slice))
                updateActiveModule(forTime: t)
                // Do NOT toggle play state — spec §4 wants the drag to
                // keep playing (or stay paused) without changing mode.
            }
    }

    private func updateActiveModule(forTime t: TimeInterval) {
        if let band = moduleBands.first(where: { t >= $0.offset && t < $0.offset + $0.durationInAudio }) {
            activeModuleId = band.module.id
        } else {
            activeModuleId = nil
        }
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
            // Resume from wherever the user has positioned the scrubber.
            // If they haven't seeked anywhere yet, `player.currentTime`
            // is 0 and we play from the top with the first band's
            // boundary. If they've tapped a module band or bookmark
            // while idle (seek-and-hold), pick up from there.
            let startAt = player.currentTime
            let sliceEnd: TimeInterval?
            if continuePastModule {
                sliceEnd = nil
            } else if let band = moduleBands.first(where: { startAt >= $0.offset && startAt < $0.offset + $0.durationInAudio }) {
                sliceEnd = band.offset + band.durationInAudio
                activeModuleId = band.module.id
            } else {
                sliceEnd = firstBandEnd()
                if startAt == 0 {
                    activeModuleId = moduleBands.first?.module.id
                }
            }
            player.play(from: startAt, until: sliceEnd)
        }
    }

    private func firstBandEnd() -> TimeInterval? {
        guard let first = moduleBands.first else { return nil }
        return first.offset + first.durationInAudio
    }

    /// Tap on a module band: seek-and-respect-play-state (§5 of spec).
    /// If audio was playing, keep playing from the band's start.
    /// If audio was paused or idle, seek-and-hold at the band's start —
    /// don't auto-start playback. This kills the reset-to-top bug that
    /// was visible when a paused tap flashed through `play.from:` and
    /// the tick task reported stale `0`.
    private func playModule(_ module: SessionModule) {
        guard hasAudio else { return }
        guard let band = moduleBands.first(where: { $0.module.id == module.id }) else { return }
        // Tapping a module is explicit navigation — drop any attempt
        // selection so the summary card returns and the slice is
        // module-scoped (re-honoring the continue-past-module toggle).
        selectedAttempt = nil
        selectedClusterAttempts = []
        selectedClusterIndex = 0
        sliceIsAttemptScoped = false
        let sliceEnd: TimeInterval? = continuePastModule ? nil : band.offset + band.durationInAudio
        activeModuleId = module.id
        switch player.state {
        case .playing:
            player.seek(to: band.offset, slice: .some(sliceEnd))
        case .paused, .idle:
            // Seek-and-hold. If idle (never played), prime the player by
            // seeking — the transport's main play button will start
            // playback from the seeked offset.
            player.seek(to: band.offset, slice: .some(sliceEnd))
        }
    }

    private func seekToAttempt(_ attempt: Attempt) {
        guard hasAudio, player.duration > 0 else { return }
        let offset = max(0, attempt.startedAt.timeIntervalSince(timelineAnchor))
        // Out-of-range attempts shouldn't even be tappable (guard above),
        // but clamp defensively.
        let safe = min(offset, player.duration)
        // Re-apply a sensible slice-end based on where we land.
        let slice: TimeInterval?
        if continuePastModule {
            slice = nil
        } else if let band = moduleBands.first(where: { safe >= $0.offset && safe < $0.offset + $0.durationInAudio }) {
            slice = band.offset + band.durationInAudio
        } else {
            slice = nil
        }
        player.seek(to: safe, slice: .some(slice))
        updateActiveModule(forTime: safe)
        // Seek-and-respect-play-state (spec §5): do NOT auto-start
        // playback if we were paused. Just reposition.
    }

    // MARK: - Attempt selection + bounded per-attempt playback

    /// Rep-mode attempts don't carry `durationSeconds`. When we can't
    /// read one, fall back to this window so attempt slices are still
    /// bounded and the player stops on its own.
    private static let attemptFallbackDuration: TimeInterval = 10

    private func selectCluster(_ cluster: BookmarkCluster) {
        guard !cluster.attempts.isEmpty else { return }
        selectedClusterAttempts = cluster.attempts
        selectedClusterIndex = 0
        let first = cluster.attempts[0]
        selectedAttempt = first
        playAttemptSlice(first)
    }

    private func stepCluster(delta: Int) {
        let next = selectedClusterIndex + delta
        guard next >= 0, next < selectedClusterAttempts.count else { return }
        selectedClusterIndex = next
        let attempt = selectedClusterAttempts[next]
        selectedAttempt = attempt
        playAttemptSlice(attempt)
    }

    private func clearSelection() {
        selectedAttempt = nil
        selectedClusterAttempts = []
        selectedClusterIndex = 0
        sliceIsAttemptScoped = false
        // Restore a sensible module-scoped slice end so the next module
        // boundary still stops playback unless the user opted out.
        if continuePastModule {
            player.setSliceEnd(nil)
        } else if let activeId = activeModuleId,
                  let band = moduleBands.first(where: { $0.module.id == activeId }) {
            player.setSliceEnd(band.offset + band.durationInAudio)
        } else {
            player.setSliceEnd(nil)
        }
    }

    /// Seek the player to the attempt's start offset and bound the slice
    /// to `offset + durationSeconds` (falling back to 10s for rep-mode
    /// attempts that don't carry a duration). Respects play state — if
    /// the player was playing, it continues from the new offset; if
    /// paused or idle, it stays put until the user taps play.
    private func playAttemptSlice(_ attempt: Attempt) {
        guard hasAudio, player.duration > 0 else { return }
        let offset = max(0, attempt.startedAt.timeIntervalSince(timelineAnchor))
        let safeOffset = min(offset, player.duration)
        let dur: TimeInterval = {
            if let d = attempt.durationSeconds, d > 0 { return TimeInterval(d) }
            return Self.attemptFallbackDuration
        }()
        let sliceEnd = min(safeOffset + max(1, dur), player.duration)
        sliceIsAttemptScoped = true
        player.seek(to: safeOffset, slice: .some(sliceEnd))
        updateActiveModule(forTime: safeOffset)
    }

    private func showToast(_ message: String) {
        toastMessage = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toastMessage == message { toastMessage = nil }
        }
    }

    // MARK: - Attempt detail card

    private func attemptDetailCard(_ attempt: Attempt) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("Attempt").ppSectionLabel()
                    Spacer()
                    Button {
                        clearSelection()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Back to summary")
                        }
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppAccent)
                    }
                    .buttonStyle(.plain)
                }
                if selectedClusterAttempts.count > 1 {
                    HStack(spacing: 10) {
                        Button { stepCluster(delta: -1) } label: {
                            Image(systemName: "chevron.left.circle.fill")
                                .font(.system(size: 20))
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedClusterIndex == 0)
                        .opacity(selectedClusterIndex == 0 ? 0.3 : 1)
                        Text("\(selectedClusterIndex + 1) of \(selectedClusterAttempts.count)")
                            .font(PPFont.mono(11))
                            .foregroundStyle(Color.ppMuted)
                        Button { stepCluster(delta: 1) } label: {
                            Image(systemName: "chevron.right.circle.fill")
                                .font(.system(size: 20))
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedClusterIndex == selectedClusterAttempts.count - 1)
                        .opacity(selectedClusterIndex == selectedClusterAttempts.count - 1 ? 0.3 : 1)
                        Spacer()
                    }
                }
                HStack(spacing: 10) {
                    outcomePill(for: attempt)
                    Text("\(attempt.tempo) bpm")
                        .font(PPFont.mono(12, weight: .medium))
                        .foregroundStyle(Color.ppInk)
                    Spacer()
                    Text(timeString(attempt.startedAt))
                        .font(PPFont.mono(11.5))
                        .foregroundStyle(Color.ppMuted)
                }
                HStack(spacing: 12) {
                    if let moduleId = attempt.moduleId,
                       let module = modules.first(where: { $0.id == moduleId }) {
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(module.kind.ppColor)
                                .frame(width: 3, height: 14)
                            Text(module.kind.label)
                                .font(PPFont.small)
                                .foregroundStyle(Color.ppInk2)
                        }
                    }
                    if let seg = state.segment(for: attempt.segmentId) {
                        Text(seg.name)
                            .font(PPFont.small)
                            .foregroundStyle(Color.ppInk2)
                    }
                    Spacer()
                }
                if attempt.mode == .rep, let reps = attempt.repResults, !reps.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Reps").ppSectionLabel()
                        HStack(spacing: 5) {
                            ForEach(Array(reps.enumerated()), id: \.offset) { _, r in
                                Circle()
                                    .fill(color(forRep: r))
                                    .frame(width: 8, height: 8)
                            }
                        }
                    }
                }
            }
        }
    }

    private func outcomePill(for attempt: Attempt) -> some View {
        let (label, color): (String, Color) = {
            switch outcomeCategory(for: attempt) {
            case .clean: return ("Clean", .ppClean)
            case .rough: return ("Rough", .ppRough)
            case .mixed: return ("Mixed", .ppMixed)
            case .none:  return ("—", .ppTert)
            }
        }()
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(PPFont.small)
                .foregroundStyle(Color.ppInk)
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(Color.ppPaper2)
        .overlay(Capsule().strokeBorder(Color.ppLine, lineWidth: 1))
        .clipShape(Capsule())
    }

    private func color(forRep r: AttemptResult) -> Color {
        switch r {
        case .clean, .solid:       return .ppClean
        case .rough, .roughOverall: return .ppRough
        case .mixed:               return .ppMixed
        }
    }

    private func timeString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: d)
    }

    private var toastOverlay: some View {
        VStack {
            if let toastMessage {
                Text(toastMessage)
                    .font(PPFont.small)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.ppInk.opacity(0.9))
                    .clipShape(Capsule())
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            Spacer()
        }
        .animation(.easeInOut(duration: 0.2), value: toastMessage)
        .allowsHitTesting(false)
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

    // MARK: - Inline summary (attempt counts + per-module)

    private var summaryCard: some View {
        let atts = state.attemptsInSession(sessionId)
        let counts = attemptOutcomeCounts(attempts: atts)
        let segmentsPracticed = Set(atts.map { $0.segmentId }).count
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Summary").ppSectionLabel()
                HStack(spacing: 10) {
                    KPI("Attempts", value: "\(atts.count)", unit: nil)
                    KPI("Sections", value: "\(segmentsPracticed)", unit: nil)
                    KPI("Modules", value: "\(modules.count)", unit: nil)
                }
                HStack(spacing: 10) {
                    outcomeChip(label: "Clean", count: counts.clean, tint: .ppClean)
                    outcomeChip(label: "Mixed", count: counts.mixed, tint: .ppMixed)
                    outcomeChip(label: "Rough", count: counts.rough, tint: .ppRough)
                    if counts.none > 0 {
                        outcomeChip(label: "Unscored", count: counts.none, tint: .ppTert)
                    }
                }
                if !modules.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Per module").ppSectionLabel()
                        VStack(spacing: 4) {
                            ForEach(modules) { module in
                                perModuleRow(module: module,
                                             count: state.attemptsInModule(module.id).count)
                            }
                        }
                    }
                }
            }
        }
    }

    private func outcomeChip(label: String, count: Int, tint: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(tint).frame(width: 8, height: 8)
            Text(label)
                .font(PPFont.small)
                .foregroundStyle(Color.ppInk2)
            Text("\(count)")
                .font(PPFont.mono(12, weight: .semibold))
                .foregroundStyle(Color.ppInk)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(Color.ppPaper2)
        .overlay(
            Capsule().strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(Capsule())
    }

    private func perModuleRow(module: SessionModule, count: Int) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(module.kind.ppColor)
                .frame(width: 3, height: 16)
            Text(module.kind.label)
                .font(PPFont.small)
                .foregroundStyle(Color.ppInk2)
            Spacer()
            Text("\(count) attempt\(count == 1 ? "" : "s")")
                .font(PPFont.mono(11.5))
                .foregroundStyle(Color.ppMuted)
        }
        .padding(.vertical, 2)
    }

    private struct OutcomeCounts {
        var clean = 0, mixed = 0, rough = 0, none = 0
    }

    private func attemptOutcomeCounts(attempts: [Attempt]) -> OutcomeCounts {
        var out = OutcomeCounts()
        for a in attempts {
            switch outcomeCategory(for: a) {
            case .clean: out.clean += 1
            case .mixed: out.mixed += 1
            case .rough: out.rough += 1
            case .none:  out.none += 1
            }
        }
        return out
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
        let anchor = timelineAnchor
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
