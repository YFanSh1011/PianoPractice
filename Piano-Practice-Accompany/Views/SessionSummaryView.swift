import SwiftUI

/// Shown as a full-screen cover after a session ends. Presents a module-by-
/// module timeline, highlights from the session, and a notes field.
struct SessionSummaryView: View {
    @Bindable var state: AppState
    let sessionId: UUID
    @State private var noteDraft: String = ""
    @State private var showReview = false

    private var session: Session? { state.session(for: sessionId) }

    private var modules: [SessionModule] {
        state.modules(for: sessionId)
    }

    private var piece: Piece? {
        guard let session else { return nil }
        return state.piece(for: session.pieceId)
    }

    private var durationString: String {
        guard let session, let d = session.durationSeconds else { return "—" }
        let m = d / 60
        if m < 1 { return "\(d)s" }
        return "\(m) min"
    }

    private var dateString: String {
        guard let session else { return "" }
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: session.startedAt)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    if hasAudio {
                        listenButton
                    }
                    timeline
                    highlights
                    notesSection
                }
                .padding()
            }
            .sheet(isPresented: $showReview) {
                SessionReviewView(state: state, sessionId: sessionId)
            }
            .navigationTitle("Session complete")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        saveNote()
                        state.activeCover = nil
                    }
                }
            }
            .onAppear {
                noteDraft = session?.note ?? ""
            }
        }
    }

    private var hasAudio: Bool {
        AudioRecording.fileExists(for: sessionId, recording: session?.audioRecording)
    }

    private var listenButton: some View {
        Button {
            showReview = true
        } label: {
            Label("Listen to this session", systemImage: "play.circle.fill")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let piece {
                Text(piece.name).font(.title2.bold())
            }
            Text(dateString).foregroundStyle(.secondary)
            Text("Duration · \(durationString)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Timeline")
                .font(.headline)
            ForEach(modules) { module in
                ModuleTimelineRow(module: module, state: state)
            }
        }
    }

    private var highlights: some View {
        let highlights = computeHighlights()
        return VStack(alignment: .leading, spacing: 8) {
            Text("Highlights")
                .font(.headline)
            if highlights.isEmpty {
                Text("A quiet session — nothing major to call out.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(highlights.enumerated()), id: \.offset) { _, line in
                    Label(line, systemImage: "sparkle")
                        .font(.subheadline)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notes")
                .font(.headline)
            TextField("How did this session go?", text: $noteDraft, axis: .vertical)
                .lineLimit(4...10)
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private func saveNote() {
        state.updateSessionNote(sessionId: sessionId, note: noteDraft)
    }

    private func computeHighlights() -> [String] {
        guard let session else { return [] }
        let atts = state.attemptsInSession(session.id)
        var out: [String] = []

        // Tempo bumps: for each segment, compare first attempt tempo in session
        // to final segment.currentTempo.
        let grouped = Dictionary(grouping: atts, by: { $0.segmentId })
        for (segId, segAttempts) in grouped {
            guard let segment = state.segment(for: segId) else { continue }
            let startTempo = segAttempts.sorted { $0.startedAt < $1.startedAt }.first?.tempo
            if let startTempo, segment.currentTempo > startTempo {
                out.append("Bumped \(segment.name) from \(startTempo) → \(segment.currentTempo) BPM")
            }
        }

        // Promoted to maintenance during this session (approximation: attempts
        // in session reached target and segment is now maintenance).
        let promotedCount = grouped.keys.compactMap { state.segment(for: $0) }
            .filter { $0.status == .maintenance }
            .count
        if promotedCount > 0 {
            out.append("\(promotedCount) segment(s) in maintenance")
        }

        // Segments created during a segmentation module.
        let segMods = modules.filter { $0.kind == .segmentation }
        let createdCount = state.segments.filter { seg in
            segMods.contains { module in
                seg.createdAt >= module.startedAt &&
                (module.endedAt.map { seg.createdAt <= $0 } ?? true)
            }
        }.count
        if createdCount > 0 {
            out.append("Created \(createdCount) new segment(s)")
        }

        // Run-through results.
        for m in modules where m.kind == .runThrough {
            if let r = m.runThroughResult {
                let label: String = {
                    switch r {
                    case .solid: return "Solid"
                    case .mixed: return "Mixed"
                    case .roughOverall: return "Rough"
                    default: return "—"
                    }
                }()
                out.append("Run-through: \(label)")
            }
        }

        return out
    }
}

struct ModuleTimelineRow: View {
    let module: SessionModule
    let state: AppState

    private var timeString: String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: module.startedAt)
    }

    private var durationString: String {
        guard let d = module.durationSeconds else { return "in progress" }
        let m = d / 60
        let s = d % 60
        if m < 1 { return "\(s)s" }
        return "\(m)m \(s)s"
    }

    private var attempts: [Attempt] {
        state.attemptsInModule(module.id)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack {
                Text(timeString)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(width: 70, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: module.kind.systemImage)
                        .foregroundStyle(Color.accentColor)
                    Text(module.kind.label)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(durationString)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                details
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var details: some View {
        switch module.kind {
        case .guidedPractice:
            if attempts.isEmpty {
                Text("(No attempts)").font(.caption).foregroundStyle(.secondary)
            } else {
                let grouped = Dictionary(grouping: attempts, by: { $0.segmentId })
                ForEach(Array(grouped.keys), id: \.self) { segId in
                    if let segment = state.segment(for: segId), let a = grouped[segId]?.last {
                        Text("• \(segment.name): \(attemptSummary(a)) at \(a.tempo) BPM")
                            .font(.caption)
                    }
                }
            }
        case .freePractice:
            if attempts.isEmpty {
                Text("No structured activity")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("\(attempts.count) ad-hoc attempt(s)")
                    .font(.caption)
            }
        case .segmentation:
            Text("Segmentation work")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .runThrough:
            if let r = module.runThroughResult {
                let label: String = {
                    switch r {
                    case .solid: return "Solid"
                    case .mixed: return "Mixed"
                    case .roughOverall: return "Rough"
                    default: return "—"
                    }
                }()
                Text("Result: \(label)")
                    .font(.caption)
            } else {
                Text("No result recorded")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func attemptSummary(_ a: Attempt) -> String {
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
