import SwiftUI
import AVFoundation

/// Sheet shown when the user taps "Start session" on a piece. Offers three
/// starting modes per §4.1 of the session-model addendum and an optional
/// audio-recording toggle per §4 of the audio-recording addendum.
struct StartSessionSheet: View {
    @Bindable var state: AppState
    let piece: Piece
    @Environment(\.dismiss) private var dismiss

    @State private var recordAudio: Bool = false
    @State private var permissionHint: String?
    @State private var isRequestingPermission = false

    private var recommendationPreview: String {
        let rec = RecommendationEngine.recommend(
            for: piece.id,
            pieces: state.pieces,
            segments: state.segments
        )
        let total = (rec.warmUpSegmentId == nil ? 0 : 1) + rec.pushSegmentIds.count
        if total == 0 {
            return "No segments yet — create some first."
        }
        if rec.warmUpSegmentId != nil {
            return "Warm-up + \(rec.pushSegmentIds.count) segments"
        }
        return "\(rec.pushSegmentIds.count) segments"
    }

    private var guidedDisabled: Bool {
        state.segments(for: piece.id).isEmpty
    }

    private var storageInsufficient: Bool {
        !AudioRecordingService.hasStartSpace
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("How would you like to begin?")
                        .font(.title3.weight(.semibold))
                        .padding(.horizontal)
                        .padding(.top, 8)

                    VStack(spacing: 12) {
                        modeCard(
                            kind: .guidedPractice,
                            title: "Guided practice",
                            description: "Drill recommended segments for this piece.",
                            accessory: recommendationPreview,
                            disabled: guidedDisabled
                        ) {
                            startSession(kind: .guidedPractice) {
                                startGuidedQueue()
                            }
                        }

                        modeCard(
                            kind: .freePractice,
                            title: "Free practice",
                            description: "Play freely without a prescribed plan.",
                            accessory: nil,
                            disabled: false
                        ) {
                            startSession(kind: .freePractice) {}
                        }

                        browseOnlyCard {
                            dismiss()
                        }

                        audioRecordingToggle
                    }
                    .padding(.horizontal)

                    Spacer(minLength: 16)
                }
            }
            .navigationTitle(piece.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var audioRecordingToggle: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(
                get: { recordAudio },
                set: { newValue in
                    if newValue {
                        attemptEnableRecording()
                    } else {
                        recordAudio = false
                        permissionHint = nil
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Record audio")
                        .font(.subheadline.weight(.medium))
                    Text(storageInsufficient
                         ? "Not enough free space to record."
                         : "Capture this session for playback. Stored on device only.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(storageInsufficient || isRequestingPermission)

            if let hint = permissionHint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func attemptEnableRecording() {
        permissionHint = nil
        let perm = AudioRecordingService.currentPermission
        switch perm {
        case .granted:
            recordAudio = true
        case .denied:
            recordAudio = false
            permissionHint = "Microphone access denied. Enable in Settings to record."
        case .undetermined:
            isRequestingPermission = true
            Task {
                let granted = await AudioRecordingService.requestPermission()
                await MainActor.run {
                    isRequestingPermission = false
                    if granted {
                        recordAudio = true
                    } else {
                        recordAudio = false
                        permissionHint = "Microphone access denied. Enable in Settings to record."
                    }
                }
            }
        @unknown default:
            recordAudio = false
        }
    }

    private func startSession(kind: ModuleKind, postStart: @escaping () -> Void) {
        state.startSession(pieceId: piece.id,
                           initialKind: kind,
                           enableRecording: recordAudio)
        postStart()
        dismiss()
    }

    private func startGuidedQueue() {
        let rec = RecommendationEngine.recommend(
            for: piece.id,
            pieces: state.pieces,
            segments: state.segments
        )
        let queue = rec.orderedSegmentIds
        state.drillQueue = queue
        state.drillIndex = 0
        if let first = queue.first, let seg = state.segment(for: first) {
            let tempo = (first == rec.warmUpSegmentId)
                ? RecommendationEngine.warmUpTempo(for: seg)
                : seg.currentTempo
            state.currentDrill = DrillState(segmentId: seg.id,
                                            mode: seg.defaultDrillMode,
                                            tempo: tempo)
            state.activeCover = .drill
        } else {
            state.activeCover = nil
        }
    }

    private func modeCard(kind: ModuleKind,
                          title: String,
                          description: String,
                          accessory: String?,
                          disabled: Bool,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: kind.systemImage)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let accessory {
                        Text(accessory)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .opacity(disabled ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func browseOnlyCard(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: "doc.text")
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Browse only").font(.headline)
                    Text("Open the piece without starting a session.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}
