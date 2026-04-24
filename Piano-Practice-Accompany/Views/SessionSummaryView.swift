import SwiftUI

/// Hi-fi session summary (§3.5). Hero title + KPI strip, timeline card,
/// module rows, highlights, notes. Presented as a full-screen cover.
struct SessionSummaryView: View {
    @Bindable var state: AppState
    let sessionId: UUID
    @State private var noteDraft: String = ""
    @State private var showReview = false

    private var session: Session? { state.session(for: sessionId) }
    private var modules: [SessionModule] { state.modules(for: sessionId) }

    private var piece: Piece? {
        guard let session else { return nil }
        return state.piece(for: session.pieceId)
    }

    private var durationString: String {
        guard let session, let d = session.durationSeconds else { return "—" }
        let m = d / 60
        if m < 1 { return "\(d)s" }
        return "\(m)m"
    }

    private var attemptsCount: Int {
        state.attemptsInSession(sessionId).count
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
            ZStack {
                Color.ppPaper.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        hero
                        if hasAudio {
                            listenButton
                        }
                        timelineCard
                        HStack(alignment: .top, spacing: 18) {
                            VStack(spacing: 10) {
                                ForEach(modules) { module in
                                    ModuleTimelineRow(module: module, state: state)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            VStack(spacing: 14) {
                                highlightsBlock
                                notesBlock
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(EdgeInsets(top: 32, leading: 40, bottom: 48, trailing: 40))
                }
            }
            .fullScreenCover(isPresented: $showReview) {
                SessionReviewView(state: state, sessionId: sessionId)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    PPButton("Done", style: .primary, size: .sm) {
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
        PPButton(.accent, size: .lg) {
            showReview = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "play.circle.fill")
                Text("Listen to this session")
            }
        }
    }

    private var hero: some View {
        HStack(alignment: .firstTextBaseline, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Session complete").ppSectionLabel()
                Text(piece?.name ?? "")
                    .font(PPFont.hero)
                    .foregroundStyle(Color.ppInk)
                    .lineLimit(2)
                Text(dateString)
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            }
            Spacer()
            HStack(spacing: 10) {
                KPI("Duration", value: durationString, unit: nil)
                KPI("Modules", value: "\(modules.count)", unit: nil)
                KPI("Attempts", value: "\(attemptsCount)", unit: nil)
            }
            .fixedSize()
        }
    }

    private var timelineCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Timeline").ppSectionLabel()
                timelineStrip
                HStack {
                    if let first = modules.first {
                        Text(formatHM(first.startedAt))
                    } else {
                        Text("—")
                    }
                    Spacer()
                    if let last = modules.last,
                       let ended = last.endedAt ?? session?.endedAt {
                        Text(formatHM(ended))
                    }
                }
                .font(PPFont.mono(11, weight: .regular))
                .foregroundStyle(Color.ppMuted)
            }
        }
    }

    private var timelineStrip: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                let totalDuration: Double = modules.reduce(0.0) { acc, m in
                    acc + (m.durationSeconds.map(Double.init) ?? 0)
                }
                ForEach(modules) { module in
                    let dur = Double(module.durationSeconds ?? 0)
                    let frac = totalDuration > 0 ? dur / totalDuration : 1.0 / Double(max(1, modules.count))
                    ModuleBand(kind: module.kind, label: module.kind.shortLabel)
                        .frame(width: geo.size.width * frac)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.ppLine, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .frame(height: 36)
    }

    private func formatHM(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    private var highlightsBlock: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Highlights").ppSectionLabel()
                let highlights = computeHighlights()
                if highlights.isEmpty {
                    Text("A quiet session — nothing major to call out.")
                        .font(PPFont.small)
                        .foregroundStyle(Color.ppMuted)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(highlights.enumerated()), id: \.offset) { _, h in
                            HighlightRow(icon: h.icon,
                                         title: h.title,
                                         subtitle: h.subtitle,
                                         tint: h.tint,
                                         tintWash: h.wash)
                        }
                    }
                }
            }
        }
    }

    private var notesBlock: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Notes").ppSectionLabel()
                TextField("How did this session go?", text: $noteDraft, axis: .vertical)
                    .font(PPFont.body)
                    .lineLimit(4...10)
                    .padding(10)
                    .background(Color.ppPaper2)
                    .overlay(
                        RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                            .strokeBorder(Color.ppLine, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
            }
        }
    }

    private func saveNote() {
        state.updateSessionNote(sessionId: sessionId, note: noteDraft)
    }

    // MARK: - Highlight computation

    private struct Highlight {
        let icon: String
        let title: String
        let subtitle: String
        let tint: Color
        let wash: Color
    }

    private func computeHighlights() -> [Highlight] {
        guard let session else { return [] }
        let atts = state.attemptsInSession(session.id)
        var out: [Highlight] = []

        let grouped = Dictionary(grouping: atts, by: { $0.segmentId })
        for (segId, segAttempts) in grouped {
            guard let segment = state.segment(for: segId) else { continue }
            let startTempo = segAttempts.sorted { $0.startedAt < $1.startedAt }.first?.tempo
            if let startTempo, segment.currentTempo > startTempo {
                out.append(Highlight(
                    icon: "arrow.up.right",
                    title: "Bumped \(segment.name)",
                    subtitle: "\(startTempo) → \(segment.currentTempo) BPM",
                    tint: .ppClean,
                    wash: Color(ppHex: 0xE6F1EB)
                ))
            }
        }

        let promotedCount = grouped.keys.compactMap { state.segment(for: $0) }
            .filter { $0.status == .maintenance }
            .count
        if promotedCount > 0 {
            out.append(Highlight(
                icon: "checkmark.seal.fill",
                title: "\(promotedCount) section(s) in maintenance",
                subtitle: "Target tempo locked in",
                tint: .ppClean,
                wash: Color(ppHex: 0xE6F1EB)
            ))
        }

        let segMods = modules.filter { $0.kind == .segmentation }
        let createdCount = state.segments.filter { seg in
            segMods.contains { module in
                seg.createdAt >= module.startedAt &&
                (module.endedAt.map { seg.createdAt <= $0 } ?? true)
            }
        }.count
        if createdCount > 0 {
            out.append(Highlight(
                icon: "plus.rectangle.on.rectangle",
                title: "Created \(createdCount) section(s)",
                subtitle: "New regions to drill",
                tint: .ppSeg,
                wash: .ppSegWash
            ))
        }

        for m in modules where m.kind == .runThrough {
            if let r = m.runThroughResult {
                let label: String
                let tint: Color
                switch r {
                case .solid: label = "Solid"; tint = .ppClean
                case .mixed: label = "Mixed"; tint = .ppMixed
                case .roughOverall: label = "Rough"; tint = .ppRough
                default: label = "—"; tint = .ppMuted
                }
                out.append(Highlight(
                    icon: "forward.end.alt",
                    title: "Run-through · \(label)",
                    subtitle: "Whole-piece play",
                    tint: tint,
                    wash: .ppRunWash
                ))
            }
        }

        return out
    }
}

// MARK: - Module timeline row (restyled)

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
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(module.kind.ppColor)
                .frame(width: 4)
                .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(module.kind.label)
                        .font(PPFont.bodyStrong)
                        .foregroundStyle(Color.ppInk)
                    Spacer()
                    Text(timeString)
                        .font(PPFont.mono(11.5))
                        .foregroundStyle(Color.ppMuted)
                    Text("·").foregroundStyle(Color.ppLineStrong)
                    Text(durationString)
                        .font(PPFont.mono(11.5, weight: .medium))
                        .foregroundStyle(Color.ppMuted)
                }
                details
            }
        }
        .padding(14)
        .background(Color.ppPaper)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
    }

    @ViewBuilder
    private var details: some View {
        switch module.kind {
        case .guidedPractice:
            if attempts.isEmpty {
                Text("(No attempts)")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            } else {
                let grouped = Dictionary(grouping: attempts, by: { $0.segmentId })
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(grouped.keys), id: \.self) { segId in
                        if let segment = state.segment(for: segId), let a = grouped[segId]?.last {
                            Text("• \(segment.name): \(attemptSummary(a)) at \(a.tempo) BPM")
                                .font(PPFont.small)
                                .foregroundStyle(Color.ppInk2)
                        }
                    }
                }
            }
        case .freePractice:
            if attempts.isEmpty {
                Text("No structured activity")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
            } else {
                Text("\(attempts.count) ad-hoc attempt(s)")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppInk2)
            }
        case .segmentation:
            Text("Segmentation work")
                .font(PPFont.small)
                .foregroundStyle(Color.ppMuted)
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
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppInk2)
            } else {
                Text("No result recorded")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppMuted)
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
