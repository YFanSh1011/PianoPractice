import SwiftUI

/// Small "● REC" pill shown in the toolbar while audio is recording. Per
/// §5.2 of the audio-recording addendum: no banners, no flashing, no
/// waveform.
struct RecordingIndicator: View {
    let state: AppState

    var body: some View {
        if state.audioRecorder.isRecording {
            HStack(spacing: 5) {
                Circle()
                    .fill(.red)
                    .frame(width: 7, height: 7)
                Text("REC")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.red)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.thinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.red.opacity(0.3), lineWidth: 0.5))
        }
    }
}
