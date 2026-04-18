import SwiftUI

/// "Past sessions" list on the piece dashboard — newest first, with a
/// speaker icon on rows where audio is available. Rows without audio are
/// still tappable and show the session's module timeline without a player.
struct PastSessionsSection: View {
    let state: AppState
    let pieceId: UUID
    let onOpen: (UUID) -> Void

    private var sessions: [Session] {
        state.sessions
            .filter { $0.pieceId == pieceId && $0.endedAt != nil }
            .sorted { $0.startedAt > $1.startedAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Past sessions")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            if sessions.isEmpty {
                Text("No past sessions yet.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 6) {
                    ForEach(sessions.prefix(10)) { session in
                        PastSessionRow(session: session, state: state) {
                            onOpen(session.id)
                        }
                    }
                }
            }
        }
    }
}

struct PastSessionRow: View {
    let session: Session
    let state: AppState
    let onTap: () -> Void

    private var modules: [SessionModule] {
        state.modules(for: session.id)
    }

    private var moduleSummary: String {
        let kinds = modules.map { $0.kind.shortLabel.lowercased() }
        return kinds.joined(separator: " · ")
    }

    private var durationString: String {
        guard let d = session.durationSeconds else { return "—" }
        let m = d / 60
        if m < 1 { return "\(d)s" }
        return "\(m) min"
    }

    private var dateString: String {
        let f = DateFormatter()
        f.dateFormat = "MMM d · h:mm a"
        return f.string(from: session.startedAt)
    }

    private var hasAudio: Bool {
        AudioRecording.fileExists(for: session.id, recording: session.audioRecording)
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dateString)
                        .font(.subheadline.weight(.medium))
                    HStack(spacing: 6) {
                        Text(durationString)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        if !moduleSummary.isEmpty {
                            Text("·").foregroundStyle(.tertiary)
                            Text(moduleSummary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer()
                if hasAudio {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}
