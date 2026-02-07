import SwiftUI

/// Screen for viewing and loading saved bar selections
struct SavedSelectionsView: View {
    @ObservedObject var dataManager: DataManager
    let piece: MusicPiece
    @State private var selectedSelection: SavedSelection?

    var onLoad: (SavedSelection) -> Void = { _ in }
    var onNewSelection: () -> Void = {}
    var onManage: () -> Void = {}
    var onBack: () -> Void = {}

    var savedSelections: [SavedSelection] {
        dataManager.getSavedSelections(for: piece.id)
    }

    var body: some View {
        HStack(spacing: 48) {
            // Left Panel - Saved selections list
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Text(piece.fullTitle)
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 18))
                        .fontWeight(.medium)
                        .kerning(0.5)
                        .foregroundColor(DesignTokens.Colors.textSecondary)

                    Spacer()
                }

                // List title
                Text("Saved Selections")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .kerning(0.2)
                    .foregroundColor(DesignTokens.Colors.textMuted)

                // Selections list
                VStack(spacing: 2) {
                    ForEach(savedSelections) { selection in
                        SavedSelectionItemView(
                            selection: selection,
                            isSelected: selectedSelection?.id == selection.id
                        ) {
                            selectedSelection = selection
                        }
                    }
                    Spacer()
                }
                .frame(maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)

            // Right Panel - Selection preview and actions
            VStack(spacing: 24) {
                // Preview section
                if let selected = selectedSelection {
                    VStack(spacing: 12) {
                        Text("Selected")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .kerning(0.2)
                            .foregroundColor(DesignTokens.Colors.textSecondary)

                        Text(selected.name)
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .lineSpacing(1.4 * 15 - 15)
                            .multilineTextAlignment(.center)
                            .foregroundColor(DesignTokens.Colors.textSecondary)

                        Text(selected.barsRangeText)
                            .font(.custom(DesignTokens.Typography.fontMono, size: 13))
                            .kerning(0.3)
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                }

                // Action buttons
                VStack(spacing: 16) {
                    // Load button
                    Button(action: {
                        if let selected = selectedSelection {
                            dataManager.markSelectionAsUsed(selected)
                            onLoad(selected)
                        }
                    }) {
                        Text("Load Selection")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 17))
                            .fontWeight(.medium)
                            .kerning(0.3)
                            .foregroundColor(DesignTokens.Colors.textInverted)
                            .frame(width: 200, height: 56)
                            .background(selectedSelection != nil ? DesignTokens.Colors.accentPrimary : DesignTokens.Colors.borderDefault)
                            .cornerRadius(DesignTokens.Radius.md)
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedSelection == nil)

                    // New selection button
                    Button(action: onNewSelection) {
                        Text("New Selection")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .frame(width: 200, height: 44)
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)

                    // Manage button
                    Button(action: onManage) {
                        Text("Manage Selections")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .frame(width: 200, height: 44)
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                // Back button
                Button(action: onBack) {
                    Text("Back")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .kerning(0.2)
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .frame(width: 200, height: 40)
                }
                .buttonStyle(.plain)
            }
            .frame(maxHeight: .infinity)
            .frame(width: 280)
        }
        .padding(DesignTokens.Spacing.xxxl)
        .background(DesignTokens.Colors.bgPrimary)
        .onAppear {
            // Auto-select first item
            if selectedSelection == nil {
                selectedSelection = savedSelections.first
            }
        }
    }
}

/// Individual saved selection item in the list
struct SavedSelectionItemView: View {
    let selection: SavedSelection
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selection.name)
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    Text("\(selection.barsRangeText) · Last used \(selection.lastUsedText)")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 20))
                    .foregroundColor(DesignTokens.Colors.textMuted)
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(isSelected ? DesignTokens.Colors.bgSurface : Color.clear)
            .cornerRadius(DesignTokens.Radius.sm)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SavedSelectionsView(
        dataManager: DataManager.shared,
        piece: .chopinNocturne,
        onLoad: { selection in
            print("Load: \(selection.name)")
        },
        onNewSelection: {
            print("New selection")
        },
        onManage: {
            print("Manage")
        },
        onBack: {
            print("Back")
        }
    )
    .frame(width: 1024, height: 768)
}
