import SwiftUI

/// Individual library piece item matching the design
struct LibraryItemView: View {
    let piece: MusicPiece
    let isSelected: Bool
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 0) {
                // Piece info
                VStack(alignment: .leading, spacing: 4) {
                    Text(piece.fullTitle)
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                        .fontWeight(piece.isFocus ? .medium : .regular)
                        .foregroundColor(piece.isFocus ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.textSecondary)

                    Text(piece.metadata)
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }

                Spacer()

                // Focus indicator (only shown for focused piece)
                if piece.isFocus {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(DesignTokens.Colors.accentPrimary)
                            .frame(width: 6, height: 6)

                        Text("Current focus")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                }
            }
            .frame(height: 72)
            .padding(.horizontal, 24)
            .background(piece.isFocus ? DesignTokens.Colors.bgPrimary : Color.clear)
            .cornerRadius(DesignTokens.Radius.sm)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 2) {
        LibraryItemView(piece: .chopinNocturne, isSelected: false) {}
        LibraryItemView(piece: .bachInvention, isSelected: true) {}
        LibraryItemView(piece: .debussyClairDeLune, isSelected: false) {}
    }
    .background(DesignTokens.Colors.bgSurface)
}
