import SwiftUI

/// Subtle capsule showing elapsed session time + current module. Tapping
/// opens the session controls panel.
struct SessionIndicatorView: View {
    let state: AppState
    let onTap: () -> Void
    @State private var ticker = Date()

    private var session: Session? { state.currentSession }
    private var module: SessionModule? { state.currentModule }

    private var elapsed: String {
        guard let started = session?.startedAt else { return "0:00" }
        let secs = Int(ticker.timeIntervalSince(started))
        let m = secs / 60
        let s = secs % 60
        if m >= 60 {
            let h = m / 60
            let mm = m % 60
            return String(format: "%d:%02d:%02d", h, mm, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Circle()
                    .fill(.red.opacity(0.8))
                    .frame(width: 7, height: 7)
                if let module {
                    Image(systemName: module.kind.systemImage)
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }
                Text(elapsed)
                    .font(.subheadline.monospacedDigit().weight(.medium))
                if let module {
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(module.kind.shortLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.thinMaterial)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color(.separator), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .task {
            while !Task.isCancelled {
                ticker = Date()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }
}
