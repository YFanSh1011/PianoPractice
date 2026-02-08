import SwiftUI
import Combine
import AudioToolbox

/// Reusable metronome with visual pulse and optional audio tock
struct MetronomeView: View {
    let bpm: Int

    @State private var isPlaying = false
    @State private var isPulsing = false
    @State private var isMuted = false
    @State private var timerCancellable: AnyCancellable?

    var body: some View {
        HStack(spacing: 12) {
            // Play/Pause button
            Button(action: {
                isPlaying.toggle()
                if isPlaying {
                    startTimer()
                } else {
                    stopTimer()
                }
            }) {
                ZStack {
                    Circle()
                        .fill(isPlaying ? DesignTokens.Colors.accentPrimary : Color.clear)
                        .frame(width: 36, height: 36)
                        .overlay(
                            Circle()
                                .strokeBorder(isPlaying ? Color.clear : DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                        .scaleEffect(isPulsing ? 1.15 : 1.0)

                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 14))
                        .foregroundColor(isPlaying ? DesignTokens.Colors.textInverted : DesignTokens.Colors.textSecondary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // Mute toggle
            Button(action: { isMuted.toggle() }) {
                Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 16))
                    .foregroundColor(isMuted ? DesignTokens.Colors.textMuted : DesignTokens.Colors.textSecondary)
            }
            .buttonStyle(.plain)
            .opacity(isPlaying ? 1.0 : 0.4)
            .disabled(!isPlaying)
        }
        .frame(width: 200, height: 48)
        .onDisappear {
            stopTimer()
        }
        .onChange(of: bpm) { _ in
            if isPlaying {
                stopTimer()
                startTimer()
            }
        }
    }

    private func startTimer() {
        let interval = 60.0 / Double(max(1, bpm))
        timerCancellable = Timer.publish(every: interval, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                tick()
            }
    }

    private func stopTimer() {
        timerCancellable?.cancel()
        timerCancellable = nil
        isPulsing = false
    }

    private func tick() {
        if !isMuted {
            AudioServicesPlaySystemSound(1306)
        }
        withAnimation(.easeInOut(duration: 0.15)) {
            isPulsing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeInOut(duration: 0.15)) {
                isPulsing = false
            }
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        MetronomeView(bpm: 120)
        MetronomeView(bpm: 60)
    }
    .padding()
    .background(DesignTokens.Colors.bgPrimary)
}
