import SwiftUI

/// Screen for selecting bars on the PDF before practice
struct BarSelectionView: View {
    let pdfURL: URL
    let pieceTitle: String
    @Binding var selection: BarSelection?
    var onConfirm: (_ shouldSave: Bool, _ name: String?) -> Void
    var onCancel: () -> Void

    @State private var currentPage: Int = 1
    @State private var totalPages: Int = 1
    @State private var showingSavePrompt = false
    @State private var selectionName = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: onCancel) {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16))
                        Text("Back")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                    }
                    .foregroundColor(DesignTokens.Colors.textSecondary)
                }

                Spacer()

                Text("Select Practice Bars")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                Spacer()

                Button(action: {
                    showingSavePrompt = true
                }) {
                    Text("Done")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.accentPrimary)
                }
                .disabled(selection == nil)
                .opacity(selection == nil ? 0.4 : 1.0)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 20)
            .background(DesignTokens.Colors.bgPrimary)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DesignTokens.Colors.borderSubtle)
                    .frame(height: 1)
            }

            // Instructions
            VStack(spacing: 8) {
                Text("Drag to select the bars you want to practice")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                if selection != nil {
                    HStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(DesignTokens.Colors.accentPrimary)
                        Text("Selection saved • Tap 'Done' to continue")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                            .foregroundColor(DesignTokens.Colors.textMuted)
                    }
                }
            }
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(DesignTokens.Colors.bgSurface)

            // Interactive PDF with page navigation
            ZStack {
                PDFSelectorWithNavigation(
                    pdfURL: pdfURL,
                    selection: $selection,
                    currentPage: $currentPage,
                    totalPages: $totalPages
                )
                .padding(40)
            }
            .background(DesignTokens.Colors.bgSurface)

            // Quick actions
            HStack(spacing: 16) {
                if selection != nil {
                    Button(action: {
                        selection = nil
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                            Text("Clear Selection")
                        }
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(DesignTokens.Colors.bgSurface)
                        .cornerRadius(DesignTokens.Radius.md)
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                        )
                    }
                }
            }
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .background(DesignTokens.Colors.bgPrimary)
        }
        .background(DesignTokens.Colors.bgPrimary)
        .sheet(isPresented: $showingSavePrompt) {
            SaveSelectionPrompt(
                selectionName: $selectionName,
                onSave: {
                    onConfirm(true, selectionName.isEmpty ? nil : selectionName)
                },
                onSkip: {
                    onConfirm(false, nil)
                }
            )
            .presentationDetents([.height(320)])
        }
    }
}

/// Prompt asking user if they want to save the selection
struct SaveSelectionPrompt: View {
    @Binding var selectionName: String
    @Environment(\.dismiss) var dismiss

    var onSave: () -> Void
    var onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Text("Save this selection?")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 18))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                Text("Save it to quickly access later, or just practice once.")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .foregroundColor(DesignTokens.Colors.textMuted)
                    .multilineTextAlignment(.center)
            }

            // Name input
            VStack(alignment: .leading, spacing: 8) {
                Text("Name (optional)")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                    .foregroundColor(DesignTokens.Colors.textSecondary)

                TextField("e.g., Tricky passage in bars 12-14", text: $selectionName)
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                    .padding(12)
                    .background(DesignTokens.Colors.bgSurface)
                    .cornerRadius(DesignTokens.Radius.sm)
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                            .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                    )
            }

            // Actions
            VStack(spacing: 12) {
                Button(action: {
                    dismiss()
                    onSave()
                }) {
                    Text("Save & Continue")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .fontWeight(.medium)
                        .foregroundColor(DesignTokens.Colors.textInverted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(DesignTokens.Colors.accentPrimary)
                        .cornerRadius(DesignTokens.Radius.md)
                }
                .buttonStyle(.plain)

                Button(action: {
                    dismiss()
                    onSkip()
                }) {
                    Text("Just Practice Once")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 15))
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(32)
        .background(DesignTokens.Colors.bgPrimary)
    }
}

/// Wrapper that adds page navigation to the PDF selector
struct PDFSelectorWithNavigation: View {
    let pdfURL: URL
    @Binding var selection: BarSelection?
    @Binding var currentPage: Int
    @Binding var totalPages: Int

    @State private var pdfView: InteractivePDFView?

    var body: some View {
        ZStack {
            InteractivePDFSelectorWrapper(
                pdfURL: pdfURL,
                selection: $selection,
                currentPage: $currentPage,
                totalPages: $totalPages,
                pdfView: $pdfView
            )

            // Page navigation arrows
            HStack {
                // Previous page button
                if currentPage > 1 {
                    Button(action: {
                        pdfView?.goToPreviousPage()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .frame(width: 64, height: 120)
                            .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                            .cornerRadius(DesignTokens.Radius.md)
                            .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 20)
                }

                Spacer()

                // Next page button
                if currentPage < totalPages {
                    Button(action: {
                        pdfView?.goToNextPage()
                    }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(DesignTokens.Colors.textSecondary)
                            .frame(width: 64, height: 120)
                            .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                            .cornerRadius(DesignTokens.Radius.md)
                            .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                }
            }

            // Page indicator at bottom
            VStack {
                Spacer()
                if totalPages > 1 {
                    Text("Page \(currentPage) of \(totalPages)")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textMuted)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(DesignTokens.Colors.bgPrimary.opacity(0.9))
                        .cornerRadius(DesignTokens.Radius.sm)
                        .padding(.bottom, 20)
                }
            }
        }
    }
}

/// UIViewRepresentable wrapper to capture PDF view reference
struct InteractivePDFSelectorWrapper: UIViewRepresentable {
    let pdfURL: URL
    @Binding var selection: BarSelection?
    @Binding var currentPage: Int
    @Binding var totalPages: Int
    @Binding var pdfView: InteractivePDFView?

    func makeUIView(context: Context) -> InteractivePDFView {
        let pdfView = InteractivePDFView(pdfURL: pdfURL)
        pdfView.autoScales = true
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .horizontal
        pdfView.backgroundColor = .white
        pdfView.isSelectionMode = true

        // Enable zoom and user interaction
        pdfView.isUserInteractionEnabled = true
        pdfView.minScaleFactor = pdfView.scaleFactorForSizeToFit
        pdfView.maxScaleFactor = 4.0

        pdfView.setBarSelection(selection)
        pdfView.onSelectionChanged = { newSelection in
            selection = newSelection
        }

        DispatchQueue.main.async {
            self.pdfView = pdfView
        }

        return pdfView
    }

    func updateUIView(_ pdfView: InteractivePDFView, context: Context) {
        if context.coordinator.previousSelection != selection {
            pdfView.setBarSelection(selection)
            context.coordinator.previousSelection = selection
        }

        // Update page info
        DispatchQueue.main.async {
            currentPage = pdfView.currentPageNumber
            totalPages = pdfView.totalPages
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var previousSelection: BarSelection?
    }
}

#Preview {
    if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
        BarSelectionView(
            pdfURL: pdfURL,
            pieceTitle: "Chopin — Nocturne Op.9 No.2",
            selection: .constant(.chopinBars12_14),
            onConfirm: { shouldSave, name in
                print("Confirmed - Save: \(shouldSave), Name: \(name ?? "none")")
            },
            onCancel: { print("Cancelled") }
        )
        .frame(width: 1024, height: 768)
    }
}
