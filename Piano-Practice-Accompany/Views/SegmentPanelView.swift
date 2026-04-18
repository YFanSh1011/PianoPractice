import SwiftUI

/// Unified segment panel — stats AND editable config in one view. Used
/// anywhere a user selects a section. Stats at the top (identity + KPI
/// grid + progress bar + recommendation), editable fields below (name,
/// bar range, tempo, drill mode, time signature override, regions,
/// merge, delete). Ad-hoc "Start drill" button appears when a free-
/// practice session is active.
struct SegmentPanelView: View {
    @Bindable var state: AppState
    let segmentId: UUID
    let surface: PieceSurface
    /// Fires when the user taps "Add another region" — caller enables
    /// draw mode + extends this segment.
    var onAddRegion: (() -> Void)?
    /// Fires when the segment is deleted / unmerged. Caller should pick
    /// a neighbour to select.
    var onDeleted: (() -> Void)?

    @State private var showDeleteConfirm = false
    @State private var showMergeConfirm = false
    @State private var showUnmergeConfirm = false

    private var segment: Segment? { state.segment(for: segmentId) }
    private var piece: Piece? {
        guard let segment else { return nil }
        return state.piece(for: segment.pieceId)
    }

    private var stats: SegmentStats.Summary? {
        guard let segment, let piece else { return nil }
        return SegmentStats.summary(for: segment, piece: piece, allAttempts: state.attempts)
    }

    private var barRangeText: String? {
        guard let segment else { return nil }
        if let s = segment.barStart, let e = segment.barEnd, s > 0, e > 0 {
            return s == e ? "Bar \(s)" : "Bars \(s)-\(e)"
        }
        return nil
    }

    private var finalTempo: Int {
        guard let segment, let piece else { return 120 }
        return segment.finalTargetTempo ?? piece.targetTempo ?? 120
    }

    private var progressValue: Double {
        guard let segment else { return 0 }
        let start = Double(segment.targetTempo)
        let end = Double(finalTempo)
        guard end > start else { return 1 }
        let pct = (Double(segment.currentTempo) - start) / (end - start)
        return max(0, min(1, pct))
    }

    private var cleanRateText: String {
        guard let rate = stats?.cleanRateAtCurrentTempo else { return "—" }
        return "\(Int(round(rate * 100)))%"
    }

    private var lastAttemptText: String? {
        guard let a = stats?.lastAttempt else { return nil }
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return fmt.localizedString(for: a.startedAt, relativeTo: Date())
    }

    private var showAdHocDrillButton: Bool {
        guard surface == .session else { return false }
        return state.currentModule?.kind == .freePractice
    }

    var body: some View {
        if let segment, let piece, let stats {
            VStack(alignment: .leading, spacing: 14) {
                statsCard(segment: segment, piece: piece, stats: stats)
                configCard(segment: segment, piece: piece)
                regionsCard(segment: segment)
                mergeCard(segment: segment, piece: piece)
                historyCard(segment: segment)
                deleteButton(segment: segment)
            }
            .confirmationDialog("Delete this segment?",
                                isPresented: $showDeleteConfirm,
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    state.deleteSegment(id: segment.id)
                    onDeleted?()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All attempt history for this segment will be removed.")
            }
            .confirmationDialog("Merge with the next segment?",
                                isPresented: $showMergeConfirm,
                                titleVisibility: .visible) {
                Button("Merge") { performMerge(segment: segment, piece: piece) }
                Button("Cancel", role: .cancel) {}
            } message: {
                if let next = nextAtomic(after: segment) {
                    Text("Combine '\(segment.name)' and '\(next.name)' into a single drillable segment.")
                }
            }
            .confirmationDialog("Unmerge this segment?",
                                isPresented: $showUnmergeConfirm,
                                titleVisibility: .visible) {
                Button("Unmerge", role: .destructive) {
                    state.deleteSegment(id: segment.id)
                    onDeleted?()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The child segments remain. Only the merged wrapper is removed.")
            }
        } else {
            EmptyView()
        }
    }

    // MARK: - Stats card

    private func statsCard(segment: Segment, piece: Piece, stats: SegmentStats.Summary) -> some View {
        Card(.subtle) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Selected section").ppSectionLabel()
                        let nameBinding = Binding(
                            get: { segment.name },
                            set: { new in
                                var s = segment
                                s.name = new
                                state.updateSegment(s)
                            }
                        )
                        TextField("Name", text: nameBinding)
                            .font(PPFont.display(18, weight: .medium))
                            .textFieldStyle(.plain)
                            .foregroundStyle(Color.ppInk)
                        if let r = barRangeText {
                            Text(r)
                                .font(PPFont.small)
                                .foregroundStyle(Color.ppMuted)
                        }
                    }
                    Spacer()
                    Pill(segment.defaultDrillMode.label, style: .default)
                }
                HStack(spacing: 8) {
                    KPI("Current", value: "\(segment.currentTempo)", unit: "bpm")
                    KPI("Target", value: "\(segment.targetTempo)", unit: "bpm")
                    KPI("Clean", value: cleanRateText, unit: nil)
                }
                PPProgress(value: progressValue)
                HStack(spacing: 8) {
                    Text("\(stats.attemptCount) attempt\(stats.attemptCount == 1 ? "" : "s")")
                    if let last = lastAttemptText {
                        Text("·").foregroundStyle(Color.ppLineStrong)
                        Text("last \(last)")
                    }
                    Spacer()
                    Text("Final \(finalTempo) bpm")
                }
                .font(PPFont.ui(12))
                .foregroundStyle(Color.ppMuted)
                Divider().overlay(Color.ppLine)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Recommendation").ppSectionLabel()
                    Text(stats.rationale)
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppInk2)
                }
                if showAdHocDrillButton {
                    PPButton(.accent, size: .md) {
                        startAdHocDrill(segment: segment)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                            Text("Start drill on this section")
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    // MARK: - Config card (tempo, drill mode, bar range, time sig)

    private func configCard(segment: Segment, piece: Piece) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Tempo & mode").ppSectionLabel()
                let target = Binding(
                    get: { segment.targetTempo },
                    set: { new in
                        var s = segment
                        s.targetTempo = new
                        state.updateSegment(s)
                    }
                )
                HStack {
                    Text("Target tempo").font(PPFont.body)
                    Spacer()
                    TempoField(value: target)
                }
                let finalBinding = Binding(
                    get: { segment.finalTargetTempo ?? (piece.targetTempo ?? 120) },
                    set: { new in
                        var s = segment
                        s.finalTargetTempo = new
                        state.updateSegment(s)
                    }
                )
                HStack {
                    Text("Final target").font(PPFont.body)
                    Spacer()
                    TempoField(value: finalBinding)
                }
                HStack {
                    Text("Current working tempo").font(PPFont.body)
                    Spacer()
                    Text("\(segment.currentTempo) BPM")
                        .font(PPFont.mono(13, weight: .medium))
                        .foregroundStyle(Color.ppMuted)
                }

                Divider().overlay(Color.ppLine)

                let modeBinding = Binding(
                    get: { segment.defaultDrillMode },
                    set: { new in
                        var s = segment
                        s.defaultDrillMode = new
                        state.updateSegment(s)
                    }
                )
                PPSegmentedControl(
                    options: [
                        .init(id: DrillMode.rep, label: "Rep"),
                        .init(id: DrillMode.time, label: "Time"),
                    ],
                    selection: modeBinding
                )
                if segment.defaultDrillMode == .rep {
                    let reps = Binding(
                        get: { segment.repModeTargetReps },
                        set: { new in
                            var s = segment
                            s.repModeTargetReps = new
                            state.updateSegment(s)
                        }
                    )
                    Stepper("Target consecutive reps: \(segment.repModeTargetReps)",
                            value: reps, in: 3...10)
                        .font(PPFont.body)
                } else {
                    let secs = Binding(
                        get: { segment.timeModeDurationSeconds },
                        set: { new in
                            var s = segment
                            s.timeModeDurationSeconds = new
                            state.updateSegment(s)
                        }
                    )
                    Stepper("Duration: \(segment.timeModeDurationSeconds)s",
                            value: secs, in: 15...180, step: 15)
                        .font(PPFont.body)
                }

                Divider().overlay(Color.ppLine)

                Text("Bar range (optional)").ppSectionLabel()
                let startBar = Binding(
                    get: { segment.barStart ?? 0 },
                    set: { new in
                        var s = segment
                        s.barStart = new == 0 ? nil : new
                        state.updateSegment(s)
                    }
                )
                let endBar = Binding(
                    get: { segment.barEnd ?? 0 },
                    set: { new in
                        var s = segment
                        s.barEnd = new == 0 ? nil : new
                        state.updateSegment(s)
                    }
                )
                HStack {
                    Text("Start bar").font(PPFont.body)
                    Spacer()
                    BarNumberField(value: startBar)
                }
                HStack {
                    Text("End bar").font(PPFont.body)
                    Spacer()
                    BarNumberField(value: endBar)
                }
                if let s = segment.barStart, let e = segment.barEnd, s > 0, e > 0 {
                    Button {
                        var seg = segment
                        seg.name = s == e ? "Bar \(s)" : "Bars \(s)-\(e)"
                        state.updateSegment(seg)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "text.badge.checkmark")
                            Text("Rename section to \"Bars \(s)-\(e)\"")
                        }
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppAccent)
                    }
                }

                Divider().overlay(Color.ppLine)

                Text("Time signature").ppSectionLabel()
                let pieceBeats = piece.beatsPerMeasure ?? 4
                HStack {
                    Text("Piece default").font(PPFont.body)
                    Spacer()
                    Text("\(pieceBeats) beats/measure")
                        .font(PPFont.mono(13))
                        .foregroundStyle(Color.ppMuted)
                }
                let override = Binding(
                    get: { segment.beatsPerMeasureOverride ?? 0 },
                    set: { new in
                        var s = segment
                        s.beatsPerMeasureOverride = new == 0 ? nil : new
                        state.updateSegment(s)
                    }
                )
                HStack {
                    Text("Override").font(PPFont.body)
                    Spacer()
                    BeatsPerMeasurePicker(value: override, includeUnset: true)
                }
            }
        }
    }

    // MARK: - Regions

    private func regionsCard(segment: Segment) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Regions").ppSectionLabel()
                ForEach(Array(segment.bounds.enumerated()), id: \.offset) { index, bounds in
                    HStack {
                        Text("Region \(index + 1)")
                            .font(PPFont.body)
                        Spacer()
                        Text("Page \(bounds.pageIndex + 1)")
                            .font(PPFont.mono(12))
                            .foregroundStyle(Color.ppMuted)
                    }
                }
                if segment.kind == .atomic, let onAddRegion {
                    PPButton(.ghost, size: .sm) {
                        state.activeExtensionSegmentId = segment.id
                        onAddRegion()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.rectangle.on.rectangle")
                            Text("Add another region")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Merge / Unmerge

    @ViewBuilder
    private func mergeCard(segment: Segment, piece: Piece) -> some View {
        if segment.kind == .merged {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Merged from").ppSectionLabel()
                    if let ids = segment.childSegmentIds {
                        ForEach(ids, id: \.self) { cid in
                            if let child = state.segment(for: cid) {
                                Text(child.name)
                                    .font(PPFont.small)
                                    .foregroundStyle(Color.ppMuted)
                            }
                        }
                    }
                    PPButton(.danger, size: .sm) {
                        showUnmergeConfirm = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.branch")
                            Text("Unmerge")
                        }
                    }
                }
            }
        } else if canMergeWithNext(segment: segment) {
            Card {
                PPButton(.default, size: .md) {
                    showMergeConfirm = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.stack")
                        Text("Merge with next section")
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: - History

    private func historyCard(segment: Segment) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recent attempts").ppSectionLabel()
                AttemptHistoryView(state: state, segmentId: segment.id)
            }
        }
    }

    // MARK: - Delete

    private func deleteButton(segment: Segment) -> some View {
        PPButton(.danger, size: .md) {
            showDeleteConfirm = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "trash")
                Text("Delete section")
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Helpers

    private func canMergeWithNext(segment: Segment) -> Bool {
        guard segment.kind == .atomic else { return false }
        if isMergeChild(segment.id) { return false }
        return nextAtomic(after: segment) != nil
    }

    private func nextAtomic(after segment: Segment) -> Segment? {
        let pieceSegments = state.segments(for: segment.pieceId)
        let sorted = GeometricSort.sortedForDisplay(pieceSegments: pieceSegments)
        let mergeChildren = state.childrenOfMergedSegments(pieceId: segment.pieceId)
        guard let idx = sorted.firstIndex(where: { $0.id == segment.id }) else { return nil }
        for next in sorted[(idx + 1)...] {
            if next.kind == .atomic && !mergeChildren.contains(next.id) {
                return next
            }
        }
        return nil
    }

    private func isMergeChild(_ id: UUID) -> Bool {
        guard let seg = state.segment(for: id) else { return false }
        return state.childrenOfMergedSegments(pieceId: seg.pieceId).contains(id)
    }

    private func performMerge(segment: Segment, piece: Piece) {
        guard let next = nextAtomic(after: segment) else { return }
        let lower = min(segment.currentTempo, next.currentTempo)
        let mergedTempo = max(40, Int(Double(lower) * 0.8))
        let name: String = {
            if let a = parseBarName(segment.name), let b = parseBarName(next.name) {
                return "Bars \(min(a.start, b.start))-\(max(a.end, b.end))"
            }
            return "\(segment.name) + \(next.name)"
        }()
        let merged = Segment(
            pieceId: segment.pieceId,
            kind: .merged,
            bounds: segment.bounds + next.bounds,
            childSegmentIds: [segment.id, next.id],
            name: name,
            targetTempo: mergedTempo,
            finalTargetTempo: piece.targetTempo,
            currentTempo: mergedTempo,
            defaultDrillMode: segment.defaultDrillMode,
            repModeTargetReps: segment.repModeTargetReps,
            timeModeDurationSeconds: segment.timeModeDurationSeconds,
            createdAt: Date()
        )
        state.addSegment(merged)
    }

    private func parseBarName(_ name: String) -> (start: Int, end: Int)? {
        let pattern = #"Bars?\s+(\d+)(?:\s*[-–]\s*(\d+))?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(name.startIndex..., in: name)
        guard let match = regex.firstMatch(in: name, range: range) else { return nil }
        guard let r1 = Range(match.range(at: 1), in: name), let start = Int(name[r1]) else { return nil }
        let end: Int
        if match.range(at: 2).location != NSNotFound,
           let r2 = Range(match.range(at: 2), in: name),
           let v = Int(name[r2]) {
            end = v
        } else {
            end = start
        }
        return (start, end)
    }

    private func startAdHocDrill(segment: Segment) {
        guard state.currentSession != nil else { return }
        state.currentDrill = DrillState(
            segmentId: segment.id,
            mode: segment.defaultDrillMode,
            tempo: segment.currentTempo
        )
        state.drillQueue = [segment.id]
        state.drillIndex = 0
        state.activeCover = .drill
    }
}
