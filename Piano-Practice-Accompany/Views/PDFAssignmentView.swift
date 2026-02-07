import SwiftUI
import UniformTypeIdentifiers

/// Screen for assigning/changing PDF for a piece
struct PDFAssignmentView: View {
    @ObservedObject var dataManager: DataManager
    let piece: MusicPiece
    @State private var selectedPDFFileName: String?
    @State private var isPickerPresented = false

    var onSave: (String?) -> Void
    var onCancel: () -> Void

    init(dataManager: DataManager, piece: MusicPiece, onSave: @escaping (String?) -> Void, onCancel: @escaping () -> Void) {
        self.dataManager = dataManager
        self.piece = piece
        self.onSave = onSave
        self.onCancel = onCancel
        _selectedPDFFileName = State(initialValue: piece.pdfFileName)
    }

    var body: some View {
        HStack(spacing: 48) {
            // Left Panel
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text(piece.fullTitle)
                        .font(.custom(DesignTokens.Typography.fontPrimary, size: 24))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textPrimary)

                    Text("\(piece.key) · Last practiced \(piece.lastPracticedText)")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                }

                // Divider
                Rectangle()
                    .fill(DesignTokens.Colors.borderSubtle)
                    .frame(height: 1)

                // Section title
                Text("Sheet Music PDF")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .kerning(0.2)
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                // Current PDF card
                if let fileName = selectedPDFFileName {
                    HStack(spacing: 16) {
                        // PDF icon
                        ZStack {
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                .fill(DesignTokens.Colors.accentPrimary)
                                .frame(width: 48, height: 48)

                            Image(systemName: "doc.text")
                                .font(.system(size: 24))
                                .foregroundColor(DesignTokens.Colors.textInverted)
                        }

                        // PDF info
                        VStack(alignment: .leading, spacing: 4) {
                            Text(fileName)
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                                .foregroundColor(DesignTokens.Colors.textPrimary)
                                .lineLimit(1)

                            Text("PDF document")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.textMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        // Change button
                        Button(action: {
                            isPickerPresented = true
                        }) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 20))
                                .foregroundColor(DesignTokens.Colors.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                    .background(DesignTokens.Colors.bgSurface)
                    .cornerRadius(DesignTokens.Radius.md)
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                    )

                    // Or text
                    Text("or")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .frame(maxWidth: .infinity)
                }

                // Upload area
                Button(action: {
                    isPickerPresented = true
                }) {
                    VStack(spacing: 12) {
                        Image(systemName: "arrow.up.doc")
                            .font(.system(size: 40))
                            .foregroundColor(DesignTokens.Colors.textMuted)

                        Text("Upload new PDF")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                            .foregroundColor(DesignTokens.Colors.textSecondary)

                        Text("Tap to browse")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .background(DesignTokens.Colors.bgSurface)
                    .cornerRadius(DesignTokens.Radius.md)
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                            .stroke(DesignTokens.Colors.borderDefault, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    )
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)

            // Right Panel - Actions
            VStack(spacing: 24) {
                // Save button
                Button(action: {
                    onSave(selectedPDFFileName)
                }) {
                    Text("Save")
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

                // Cancel button
                Button(action: onCancel) {
                    Text("Cancel")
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
        .fileImporter(
            isPresented: $isPickerPresented,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            handlePDFSelection(result)
        }
    }

    private func handlePDFSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            selectedPDFFileName = url.lastPathComponent
        case .failure(let error):
            print("Error selecting PDF: \(error.localizedDescription)")
        }
    }
}

#Preview {
    PDFAssignmentView(
        dataManager: DataManager.shared,
        piece: .chopinNocturne,
        onSave: { fileName in
            print("Save: \(fileName ?? "none")")
        },
        onCancel: {
            print("Cancel")
        }
    )
    .frame(width: 1024, height: 768)
}
