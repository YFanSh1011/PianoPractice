import SwiftUI

struct SettingsView: View {
    @Bindable var state: AppState
    @State private var showResetConfirm = false

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }

    private var totalAudioBytes: Int64 {
        state.sessions.reduce(Int64(0)) { acc, session in
            guard AudioRecording.fileExists(for: session.id, recording: session.audioRecording) else {
                return acc
            }
            return acc + AudioRecording.fileSize(for: session.id)
        }
    }

    private var totalAudioDisplay: String {
        ByteCountFormatter.string(fromByteCount: totalAudioBytes, countStyle: .file)
    }

    var body: some View {
        Form {
            Section("About") {
                Text("Piano Practice")
                    .font(.headline)
                Text("An iPad-native practice log for piano, built around PDF-highlighted segments and tempo progression.")
                    .foregroundStyle(.secondary)
            }

            Section("Audio recordings") {
                NavigationLink {
                    AudioStorageView(state: state)
                } label: {
                    HStack {
                        Label("Recordings", systemImage: "waveform")
                        Spacer()
                        Text(totalAudioDisplay)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Version") {
                Text(appVersion).foregroundStyle(.secondary)
            }

            Section("Danger zone") {
                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label("Reset all data", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Reset all data?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Reset", role: .destructive) {
                state.resetAllData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes all pieces, segments, sessions, and attempts.")
        }
    }
}

/// Per-session audio storage manager. Lists all sessions with audio,
/// sorted by file size (largest first), with per-row delete.
struct AudioStorageView: View {
    @Bindable var state: AppState
    @State private var reviewSessionId: UUID?

    private struct Row: Identifiable {
        var id: UUID { session.id }
        let session: Session
        let piece: Piece?
        let sizeBytes: Int64
    }

    private var rows: [Row] {
        state.sessions.compactMap { session -> Row? in
            guard AudioRecording.fileExists(for: session.id, recording: session.audioRecording) else {
                return nil
            }
            let piece = state.piece(for: session.pieceId)
            let size = AudioRecording.fileSize(for: session.id)
            return Row(session: session, piece: piece, sizeBytes: size)
        }
        .sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func sizeString(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func dateString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy · h:mm a"
        return f.string(from: d)
    }

    var body: some View {
        List {
            if rows.isEmpty {
                Text("No audio recordings.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(rows) { row in
                    Button {
                        reviewSessionId = row.id
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.piece?.name ?? "Unknown piece")
                                    .font(.subheadline.weight(.medium))
                                Text(dateString(row.session.startedAt))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(sizeString(row.sizeBytes))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            state.deleteAudio(for: row.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Audio recordings")
        .fullScreenCover(item: Binding(
            get: { reviewSessionId.map { ReviewRef(id: $0) } },
            set: { reviewSessionId = $0?.id }
        )) { ref in
            SessionReviewView(state: state, sessionId: ref.id)
        }
    }

    private struct ReviewRef: Identifiable { let id: UUID }
}
