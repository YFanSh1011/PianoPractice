import SwiftUI

struct SegmentDetailSheet: View {
    @Bindable var state: AppState
    let segmentId: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteConfirm = false
    @State private var showMergeConfirm = false
    @State private var showUnmergeConfirm = false

    private var segment: Segment? { state.segment(for: segmentId) }
    private var piece: Piece? {
        guard let segment else { return nil }
        return state.piece(for: segment.pieceId)
    }

    var body: some View {
        NavigationStack {
            if let segment, let piece {
                content(segment: segment, piece: piece)
                    .navigationTitle(segment.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { dismiss() }
                        }
                    }
            } else {
                ProgressView()
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func content(segment: Segment, piece: Piece) -> some View {
        Form {
            Section("Name") {
                let nameBinding = Binding(
                    get: { segment.name },
                    set: { new in
                        var s = segment
                        s.name = new
                        state.updateSegment(s)
                    }
                )
                TextField("Name", text: nameBinding)
            }

            Section("Tempo") {
                let target = Binding(
                    get: { segment.targetTempo },
                    set: { new in
                        var s = segment
                        s.targetTempo = new
                        state.updateSegment(s)
                    }
                )
                LabeledContent("Target tempo") {
                    TempoField(value: target)
                }

                let finalTempo = Binding(
                    get: { segment.finalTargetTempo ?? (piece.targetTempo ?? 120) },
                    set: { new in
                        var s = segment
                        s.finalTargetTempo = new
                        state.updateSegment(s)
                    }
                )
                LabeledContent("Final target") {
                    TempoField(value: finalTempo)
                }

                LabeledContent("Current working tempo") {
                    Text("\(segment.currentTempo) BPM")
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Status") {
                    Text(segment.status.rawValue.capitalized)
                        .foregroundStyle(statusColor(segment.status))
                }
            }

            Section("Bar range (optional)") {
                let start = Binding(
                    get: { segment.barStart ?? 0 },
                    set: { new in
                        var s = segment
                        s.barStart = new == 0 ? nil : new
                        state.updateSegment(s)
                    }
                )
                let end = Binding(
                    get: { segment.barEnd ?? 0 },
                    set: { new in
                        var s = segment
                        s.barEnd = new == 0 ? nil : new
                        state.updateSegment(s)
                    }
                )
                HStack {
                    Text("Start bar")
                    Spacer()
                    BarNumberField(value: start)
                }
                HStack {
                    Text("End bar")
                    Spacer()
                    BarNumberField(value: end)
                }
                if let s = segment.barStart, let e = segment.barEnd, s > 0, e > 0 {
                    Button {
                        var seg = segment
                        seg.name = s == e ? "Bar \(s)" : "Bars \(s)-\(e)"
                        state.updateSegment(seg)
                    } label: {
                        Label("Rename segment to \"Bars \(s)-\(e)\"",
                              systemImage: "text.badge.checkmark")
                    }
                }
            }

            Section("Time signature") {
                let pieceBeats = piece.beatsPerMeasure ?? 4
                let override = Binding(
                    get: { segment.beatsPerMeasureOverride ?? 0 },
                    set: { new in
                        var s = segment
                        s.beatsPerMeasureOverride = new == 0 ? nil : new
                        state.updateSegment(s)
                    }
                )
                LabeledContent("Piece default") {
                    Text("\(pieceBeats) beats/measure")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("Override")
                    Spacer()
                    BeatsPerMeasurePicker(value: override, includeUnset: true)
                }
            }

            Section("Drill mode") {
                let modeBinding = Binding(
                    get: { segment.defaultDrillMode },
                    set: { new in
                        var s = segment
                        s.defaultDrillMode = new
                        state.updateSegment(s)
                    }
                )
                Picker("Mode", selection: modeBinding) {
                    ForEach(DrillMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if segment.defaultDrillMode == .rep {
                    let reps = Binding(
                        get: { segment.repModeTargetReps },
                        set: { new in
                            var s = segment
                            s.repModeTargetReps = new
                            state.updateSegment(s)
                        }
                    )
                    Stepper("Target consecutive reps: \(segment.repModeTargetReps)", value: reps, in: 3...10)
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
                }
            }

            Section("Regions") {
                ForEach(Array(segment.bounds.enumerated()), id: \.offset) { index, bounds in
                    HStack {
                        Text("Region \(index + 1)")
                        Spacer()
                        Text("Page \(bounds.pageIndex + 1)")
                            .foregroundStyle(.secondary)
                    }
                }
                if segment.kind == .atomic {
                    Button {
                        state.activeExtensionSegmentId = segment.id
                        state.segmentationModeActive = true
                        dismiss()
                    } label: {
                        Label("Add another region", systemImage: "plus.rectangle.on.rectangle")
                    }
                }
            }

            if segment.kind == .merged {
                Section("Children") {
                    if let ids = segment.childSegmentIds {
                        ForEach(ids, id: \.self) { cid in
                            if let child = state.segment(for: cid) {
                                Text(child.name)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button(role: .destructive) {
                        showUnmergeConfirm = true
                    } label: {
                        Label("Unmerge", systemImage: "arrow.triangle.branch")
                    }
                }
            } else {
                if canMergeWithNext(segment: segment) {
                    Section {
                        Button {
                            showMergeConfirm = true
                        } label: {
                            Label("Merge with next", systemImage: "rectangle.stack")
                        }
                    }
                }
            }

            if canStartAdHocDrill {
                Section {
                    Button {
                        startAdHocDrill(segment: segment)
                    } label: {
                        Label("Start drill", systemImage: "play.fill")
                    }
                }
            }

            Section("History") {
                AttemptHistoryView(state: state, segmentId: segment.id)
            }

            Section {
                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Label("Delete segment", systemImage: "trash")
                }
            }
        }
        .confirmationDialog("Delete this segment?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                let id = segment.id
                dismiss()
                state.deleteSegment(id: id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All attempt history for this segment will be removed.")
        }
        .confirmationDialog("Merge with the next segment?",
                            isPresented: $showMergeConfirm,
                            titleVisibility: .visible) {
            Button("Merge") {
                performMerge(segment: segment, piece: piece)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let next = nextAtomic(after: segment) {
                Text("Combine '\(segment.name)' and '\(next.name)' into a single drillable segment. The children remain available individually.")
            }
        }
        .confirmationDialog("Unmerge this segment?",
                            isPresented: $showUnmergeConfirm,
                            titleVisibility: .visible) {
            Button("Unmerge", role: .destructive) {
                let id = segment.id
                dismiss()
                state.deleteSegment(id: id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The child segments remain. Only the merged wrapper is removed.")
        }
    }

    private var canStartAdHocDrill: Bool {
        // Available only inside a session, and only from free practice — spec
        // §4.10. Inside guided practice the drill screen already owns the view.
        guard let current = state.currentModule else { return false }
        return current.kind == .freePractice
    }

    private func startAdHocDrill(segment: Segment) {
        guard state.currentSession != nil else { return }
        state.currentDrill = DrillState(
            segmentId: segment.id,
            mode: segment.defaultDrillMode,
            tempo: segment.currentTempo
        )
        // Drill queue of one, so the drill flow completes into end-of-recs
        // prompt which is fine — but we want to NOT prompt, just return to
        // free practice. Easiest: leave drillQueue empty; DrillFlowView's
        // advance() will detect exhaustion and show the prompt. We special-
        // case by setting drillQueue = [segment.id] so the single drill
        // completes and then shows end-of-recs which has an obvious path
        // back to free practice.
        state.drillQueue = [segment.id]
        state.drillIndex = 0
        state.activeCover = .drill
        dismiss()
    }

    private func statusColor(_ status: SegmentStatus) -> Color {
        switch status {
        case .active: return .blue
        case .maintenance: return .green
        case .archived: return .secondary
        }
    }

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
        let mergedBounds = segment.bounds + next.bounds
        let merged = Segment(
            pieceId: segment.pieceId,
            kind: .merged,
            bounds: mergedBounds,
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
        dismiss()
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
}

struct AttemptHistoryView: View {
    let state: AppState
    let segmentId: UUID

    private var attempts: [Attempt] {
        state.attempts(for: segmentId).sorted { $0.startedAt > $1.startedAt }
    }

    var body: some View {
        if attempts.isEmpty {
            Text("No attempts yet")
                .foregroundStyle(.secondary)
        } else {
            ForEach(attempts.prefix(10)) { attempt in
                HStack {
                    VStack(alignment: .leading) {
                        Text(formatted(attempt.startedAt))
                            .font(.subheadline)
                        Text(summary(attempt))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(attempt.tempo) BPM")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func formatted(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f.string(from: d)
    }

    private func summary(_ a: Attempt) -> String {
        switch a.mode {
        case .rep:
            let reps = a.repResults ?? []
            let clean = reps.filter { $0 == .clean }.count
            return "\(clean)/\(reps.count) clean"
        case .time:
            switch a.overallResult {
            case .solid: return "Solid"
            case .mixed: return "Mixed"
            case .roughOverall: return "Rough"
            default: return "—"
            }
        }
    }
}
