import Foundation
import AVFoundation

/// Simple synthesized click-track. No bundled sample — we generate a short
/// woodblock-like tick at runtime and schedule it at the requested BPM.
final class MetronomeService {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var clickBuffer: AVAudioPCMBuffer?
    private var tempo: Int = 120
    private var running = false
    private var scheduleTask: Task<Void, Never>?

    init() {
        prepareAudioSession()
        setupEngine()
    }

    private func prepareAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Non-fatal; metronome will simply be silent if audio can't init.
        }
    }

    private func setupEngine() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        clickBuffer = makeClickBuffer(format: format)
    }

    private func makeClickBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let durationSeconds: Double = 0.04
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount
        guard let channel = buffer.floatChannelData?[0] else { return buffer }
        let frequency: Double = 1200
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let envelope = exp(-t * 60)
            let value = sin(2 * .pi * frequency * t) * envelope
            channel[i] = Float(value) * 0.6
        }
        return buffer
    }

    func start(bpm: Int) {
        self.tempo = max(30, bpm)
        guard !running else {
            return
        }
        running = true
        do {
            if !engine.isRunning {
                try engine.start()
            }
            player.play()
            scheduleLoop()
        } catch {
            running = false
        }
    }

    func updateTempo(_ bpm: Int) {
        self.tempo = max(30, bpm)
    }

    func stop() {
        running = false
        scheduleTask?.cancel()
        scheduleTask = nil
        player.stop()
        if engine.isRunning {
            engine.stop()
        }
    }

    private func scheduleLoop() {
        scheduleTask?.cancel()
        scheduleTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled && self.running {
                self.playOneClick()
                let interval = 60.0 / Double(self.tempo)
                let nanos = UInt64(interval * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanos)
            }
        }
    }

    private func playOneClick() {
        guard let buffer = clickBuffer else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }
}
