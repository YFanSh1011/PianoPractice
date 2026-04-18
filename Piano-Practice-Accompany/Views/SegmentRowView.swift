import SwiftUI

/// Hi-fi section row (§2.12). 48pt tall with a 4pt-wide vertical swatch
/// in the section's module hue, then name + sub line, right-aligned
/// mono tempo, and a chevron.
struct SegmentRowView: View {
    let segment: Segment
    let isChild: Bool
    let piece: Piece
    let state: AppState
    var isSelected: Bool = false
    let onTap: () -> Void

    private var swatchColor: Color {
        switch segment.status {
        case .active:      return .ppGuided
        case .maintenance: return .ppFree
        case .archived:    return .ppTert
        }
    }

    private var subline: String {
        if segment.bounds.count > 1 {
            return "\(segment.currentTempo) BPM · \(segment.bounds.count) regions"
        }
        return "\(segment.currentTempo) BPM"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(swatchColor)
                    .frame(width: 4, height: 28)
                    .padding(.leading, isChild ? 20 : 0)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        if segment.kind == .merged {
                            Image(systemName: "rectangle.stack")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color.ppTert)
                        }
                        Text(segment.name)
                            .font(PPFont.ui(14, weight: isChild ? .regular : .medium))
                            .foregroundStyle(Color.ppInk)
                            .lineLimit(1)
                    }
                    Text(subline)
                        .font(PPFont.ui(12))
                        .foregroundStyle(Color.ppMuted)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.ppTert)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: PPRadius.sm, style: .continuous)
                    .fill(isSelected ? Color.ppAccentWash : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PPRadius.sm, style: .continuous)
                    .strokeBorder(isSelected ? Color.ppAccentLine : Color.clear,
                                  lineWidth: isSelected ? 1 : 0)
            )
            .opacity(isChild ? 0.78 : 1)
        }
        .buttonStyle(.plain)
    }
}
