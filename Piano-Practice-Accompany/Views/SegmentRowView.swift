import SwiftUI

struct SegmentRowView: View {
    let segment: Segment
    let isChild: Bool
    let piece: Piece
    let state: AppState
    var isSelected: Bool = false
    let onTap: () -> Void

    private var statusColor: Color {
        switch segment.status {
        case .active: return .blue
        case .maintenance: return .green
        case .archived: return .gray
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if segment.kind == .merged {
                            Image(systemName: "rectangle.stack")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(segment.name)
                            .font(.subheadline.weight(isChild ? .regular : .medium))
                            .lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        Text("\(segment.currentTempo) BPM")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if segment.bounds.count > 1 {
                            Text("· \(segment.bounds.count) regions")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.leading, isChild ? 22 : 8)
            .padding(.trailing, 8)
            .padding(.vertical, 6)
            .opacity(isChild ? 0.75 : 1)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color.clear,
                            lineWidth: isSelected ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
    }
}
