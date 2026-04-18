import SwiftUI

struct GlobalProgressView: View {
    @Bindable var state: AppState

    private var recentSessions: [Session] {
        state.sessions.sorted { $0.startedAt > $1.startedAt }.prefix(10).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                calendarSection
                activePiecesSection
                recentSessionsSection
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .navigationTitle("Progress")
    }

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Last 30 days")
                .font(.headline)
            PracticeCalendarGrid(sessions: state.sessions)
                .frame(height: 84)
        }
    }

    private var activePiecesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pieces")
                .font(.headline)
            if state.pieces.isEmpty {
                Text("No pieces yet").foregroundStyle(.secondary)
            } else {
                ForEach(state.pieces) { piece in
                    PieceProgressRow(state: state, piece: piece)
                }
            }
        }
    }

    private var recentSessionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent sessions")
                .font(.headline)
            if recentSessions.isEmpty {
                Text("No sessions logged yet").foregroundStyle(.secondary)
            } else {
                ForEach(recentSessions) { session in
                    SessionRow(state: state, session: session)
                }
            }
        }
    }
}

struct PieceProgressRow: View {
    let state: AppState
    let piece: Piece

    private var segments: [Segment] {
        let all = state.segments(for: piece.id)
        let children = Set(all.compactMap { $0.kind == .merged ? $0.childSegmentIds : nil }.flatMap { $0 })
        return all.filter { !children.contains($0.id) && $0.status != .archived }
    }

    private var doneCount: Int {
        segments.filter { seg in
            let final = RecommendationEngine.pieceFinalTempo(for: seg, piece: piece)
            return seg.currentTempo >= final || seg.status == .maintenance
        }.count
    }

    private var readinessPercent: Int {
        guard !segments.isEmpty else { return 0 }
        return Int(Double(doneCount) / Double(segments.count) * 100)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(piece.name).font(.headline)
                Spacer()
                Text("\(readinessPercent)% ready")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: Double(doneCount),
                         total: Double(max(1, segments.count)))
            Text("\(doneCount) of \(segments.count) segments at target")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct SessionRow: View {
    let state: AppState
    let session: Session
    @State private var expanded = false

    private var durationString: String {
        guard let d = session.durationSeconds else { return "in progress" }
        let m = d / 60
        if m < 1 { return "\(d)s" }
        return "\(m) min"
    }

    private var practicedSegments: Int {
        let attempts = state.attemptsInSession(session.id)
        return Set(attempts.map { $0.segmentId }).count
    }

    private var modules: [SessionModule] {
        state.modules(for: session.id)
    }

    private var pieceName: String {
        state.piece(for: session.pieceId)?.name ?? "Unknown piece"
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(date(session.startedAt))
                            .font(.subheadline.weight(.medium))
                        Text("\(pieceName) · \(durationString) · \(modules.count) module(s)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(14)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    Divider()
                    if modules.isEmpty {
                        Text("No module detail recorded.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(modules) { module in
                            ModuleTimelineRow(module: module, state: state)
                        }
                    }
                    if let note = session.note, !note.isEmpty {
                        Divider()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Notes")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(note)
                                .font(.subheadline)
                        }
                    }
                }
                .padding(14)
                .padding(.top, 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func date(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d · h:mm a"
        return f.string(from: d)
    }
}

struct PracticeCalendarGrid: View {
    let sessions: [Session]

    private var days: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<30).map { cal.date(byAdding: .day, value: -$0, to: today)! }.reversed()
    }

    private func duration(on day: Date) -> Int {
        let cal = Calendar.current
        let total = sessions.filter { cal.isDate($0.startedAt, inSameDayAs: day) }
            .reduce(0) { acc, s in acc + (s.durationSeconds ?? 0) }
        return total
    }

    private func intensity(for day: Date) -> Double {
        let sec = duration(on: day)
        if sec == 0 { return 0 }
        // Cap at 60 minutes for full intensity
        return min(1, Double(sec) / 3600.0)
    }

    var body: some View {
        let cols = [GridItem(.adaptive(minimum: 22, maximum: 28), spacing: 4)]
        LazyVGrid(columns: cols, spacing: 4) {
            ForEach(days, id: \.self) { day in
                let level = intensity(for: day)
                RoundedRectangle(cornerRadius: 5)
                    .fill(color(level: level))
                    .frame(height: 22)
            }
        }
    }

    private func color(level: Double) -> Color {
        if level == 0 { return Color(.secondarySystemFill) }
        return Color.accentColor.opacity(0.25 + level * 0.75)
    }
}
