import SwiftUI

/// "Past sessions" list on the Dashboard right pane. Hi-fi §3.2 point 6.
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
        VStack(alignment: .leading, spacing: 10) {
            Text("Past sessions").ppSectionLabel()
            if sessions.isEmpty {
                Text("No past sessions yet.")
                    .font(PPFont.small)
                    .foregroundStyle(Color.ppTert)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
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
        modules.map { $0.kind.shortLabel.lowercased() }.joined(separator: " · ")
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
            Card(.tight) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dateString)
                            .font(PPFont.bodyStrong)
                            .foregroundStyle(Color.ppInk)
                        HStack(spacing: 6) {
                            Text(durationString)
                                .font(PPFont.mono(11.5, weight: .medium))
                                .foregroundStyle(Color.ppMuted)
                            if !moduleSummary.isEmpty {
                                Text("·").foregroundStyle(Color.ppLineStrong)
                                Text(moduleSummary)
                                    .font(PPFont.ui(11.5))
                                    .foregroundStyle(Color.ppMuted)
                                    .lineLimit(1)
                            }
                        }
                    }
                    Spacer()
                    if hasAudio {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.ppAccent)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.ppTert)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
