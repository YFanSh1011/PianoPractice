import SwiftUI

/// Screen for managing saved selections (rename and delete)
struct ManageSelectionsView: View {
    @ObservedObject var dataManager: DataManager
    let piece: MusicPiece
    @State private var editingSelections: [SavedSelection]
    @State private var editingId: UUID?

    var onDone: () -> Void
    var onBack: () -> Void

    init(dataManager: DataManager, piece: MusicPiece, onDone: @escaping () -> Void, onBack: @escaping () -> Void) {
        self.dataManager = dataManager
        self.piece = piece
        self.onDone = onDone
        self.onBack = onBack
        _editingSelections = State(initialValue: dataManager.getSavedSelections(for: piece.id))
    }

    var body: some View {
        HStack(spacing: 48) {
            // Left Panel - Editable selections
            VStack(alignment: .leading, spacing: 24) {
                // Header
                HStack {
                    Text("Manage Saved Selections")
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 24))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    Spacer()
                }

                // Instruction
                Text("Edit names or remove selections you no longer need")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .foregroundColor(DesignTokens.Colors.textMuted)

                // Selections list
                ScrollView {
                    VStack(spacing: 16) {
                        ForEach($editingSelections) { $selection in
                            EditableSelectionItemView(
                                selection: $selection,
                                isEditing: editingId == selection.id,
                                onStartEdit: {
                                    editingId = selection.id
                                },
                                onEndEdit: {
                                    editingId = nil
                                },
                                onDelete: {
                                    deleteSelection(selection)
                                }
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)

            // Right Panel - Actions
            VStack(spacing: 24) {
                // Done button
                Button(action: {
                    saveChanges()
                    onDone()
                }) {
                    Text("Done")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 17))
                        .fontWeight(.medium)
                        .kerning(0.3)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(width: 200, height: 56)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)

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
    }

    private func deleteSelection(_ selection: SavedSelection) {
        editingSelections.removeAll { $0.id == selection.id }
    }

    private func saveChanges() {
        // Delete removed selections
        let currentIds = Set(editingSelections.map { $0.id })
        let originalSelections = dataManager.getSavedSelections(for: piece.id)

        for original in originalSelections {
            if !currentIds.contains(original.id) {
                dataManager.deleteSavedSelection(original)
            }
        }

        // Update edited selections
        for selection in editingSelections {
            dataManager.updateSavedSelection(selection)
        }
    }
}

/// Editable selection item with name field and delete button
struct EditableSelectionItemView: View {
    @Binding var selection: SavedSelection
    let isEditing: Bool
    let onStartEdit: () -> Void
    let onEndEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            // Left content - name and bars
            VStack(alignment: .leading, spacing: 8) {
                // Editable bars label
                TextField("e.g., Bars 12–14", text: $selection.name, onEditingChanged: { editing in
                    if editing {
                        onStartEdit()
                    } else {
                        onEndEdit()
                    }
                })
                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                .foregroundColor(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(Color.clear)
                .cornerRadius(DesignTokens.Radius.sm)
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                )

                // Bar info
                Text(selection.barsRangeText)
                    .font(.custom(DesignTokens.Typography.fontMono, size: 13))
                    .foregroundColor(DesignTokens.Colors.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Delete button
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 20))
                    .foregroundColor(DesignTokens.Colors.textMuted)
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(DesignTokens.Colors.bgSurface)
        .cornerRadius(DesignTokens.Radius.md)
    }
}

#Preview {
    ManageSelectionsView(
        dataManager: DataManager.shared,
        piece: .chopinNocturne,
        onDone: {
            print("Done")
        },
        onBack: {
            print("Back")
        }
    )
    .frame(width: 1024, height: 768)
}
