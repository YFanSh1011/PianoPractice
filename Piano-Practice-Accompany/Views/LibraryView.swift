import SwiftUI

/// Library screen showing all music pieces
struct LibraryView: View {
    @State private var pieces: [MusicPiece] = MusicPiece.libraryPieces
    @State private var selectedPiece: MusicPiece? = MusicPiece.chopinNocturne
    var onClose: () -> Void = {}
    var onImport: () -> Void = {}
    var onOpen: (MusicPiece) -> Void = { _ in }
    var onSetFocus: (MusicPiece) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            // Status bar
            HStack(spacing: 0) {
                Text(currentTime)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                    .kerning(0.3)
                    .foregroundColor(DesignTokens.Colors.textMuted)
                    .opacity(0.4)

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .opacity(0.3)
                }
            }
            .frame(height: 24)
            .padding(.horizontal, 32)
            .padding(.vertical, 6)

            // Header
            HStack(spacing: 0) {
                Text("Library")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .kerning(0.5)
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                Spacer()

                // Import button
                Button(action: onImport) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 18))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text("Import")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
            .frame(height: 64)
            .padding(.horizontal, 48)

            // Main content
            HStack(spacing: 48) {
                // Piece list
                VStack(spacing: 2) {
                    ForEach(pieces) { piece in
                        LibraryItemView(
                            piece: piece,
                            isSelected: selectedPiece?.id == piece.id
                        ) {
                            selectedPiece = piece
                        }
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Action panel
                VStack(spacing: 24) {
                    if let selected = selectedPiece {
                        Text(selected.fullTitle)
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .lineSpacing(1.4 * 15 - 15)
                            .multilineTextAlignment(.center)
                            .foregroundColor(DesignTokens.Colors.textSecondary)

                        // Open button
                        Button(action: { onOpen(selected) }) {
                            Text("Open")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .fontWeight(.medium)
                                .foregroundColor(DesignTokens.Colors.textInverted)
                                .frame(width: 180, height: 44)
                                .background(DesignTokens.Colors.accentPrimary)
                                .cornerRadius(DesignTokens.Radius.md)
                        }
                        .buttonStyle(.plain)

                        // Set as Focus button
                        Button(action: { onSetFocus(selected) }) {
                            Text("Set as Focus")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                                .frame(width: 180, height: 44)
                                .overlay(
                                    RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxHeight: .infinity)
                .frame(width: 280)
            }
            .padding(.horizontal, 48)
            .padding(.bottom, 48)
        }
        .background(DesignTokens.Colors.bgSurface)
    }

    private var currentTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: Date())
    }
}

#Preview {
    LibraryView(
        onClose: {
            print("Close tapped")
        },
        onImport: {
            print("Import tapped")
        },
        onOpen: { piece in
            print("Open: \(piece.fullTitle)")
        },
        onSetFocus: { piece in
            print("Set focus: \(piece.fullTitle)")
        }
    )
    .frame(width: 1024, height: 768)
}
