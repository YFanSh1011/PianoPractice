import SwiftUI

/// Library screen showing all music pieces
struct LibraryView: View {
    @ObservedObject var dataManager: DataManager
    @State private var selectedPiece: MusicPiece?
    var onClose: () -> Void = {}
    var onImport: () -> Void = {}
    var onOpen: (MusicPiece) -> Void = { _ in }
    var onSetFocus: (MusicPiece) -> Void = { _ in }
    var onViewProgress: (MusicPiece) -> Void = { _ in }
    var onEditSetup: (MusicPiece) -> Void = { _ in }

    init(dataManager: DataManager, onClose: @escaping () -> Void = {}, onImport: @escaping () -> Void = {}, onOpen: @escaping (MusicPiece) -> Void = { _ in }, onSetFocus: @escaping (MusicPiece) -> Void = { _ in }, onViewProgress: @escaping (MusicPiece) -> Void = { _ in }, onEditSetup: @escaping (MusicPiece) -> Void = { _ in }) {
        self.dataManager = dataManager
        self.onClose = onClose
        self.onImport = onImport
        self.onOpen = onOpen
        self.onSetFocus = onSetFocus
        self.onViewProgress = onViewProgress
        self.onEditSetup = onEditSetup
        _selectedPiece = State(initialValue: dataManager.pieces.first)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header with close button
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

                // Close button
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 18))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(8)
                }
                .buttonStyle(.plain)
            }
            .frame(height: 64)
            .padding(.horizontal, 48)

            // Main content
            HStack(spacing: 48) {
                // Piece list
                VStack(spacing: 2) {
                    ForEach(dataManager.pieces) { piece in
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

                        // View Progress button
                        Button(action: { onViewProgress(selected) }) {
                            Text("View Progress")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .foregroundColor(DesignTokens.Colors.textSecondary)
                                .frame(width: 180, height: 44)
                                .overlay(
                                    RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)

                        // Edit Setup button
                        Button(action: { onEditSetup(selected) }) {
                            Text("Edit Setup")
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
}

#Preview {
    LibraryView(
        dataManager: DataManager.shared,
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
