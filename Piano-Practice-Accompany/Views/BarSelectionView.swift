import SwiftUI

/// Screen for selecting bars on the PDF before practice
struct BarSelectionView: View {
    let pdfURL: URL
    let pieceTitle: String
    @Binding var selection: BarSelection?
    var onConfirm: () -> Void
    var onCancel: () -> Void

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

                Button(action: onConfirm) {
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

            // Interactive PDF
            InteractivePDFSelector(
                pdfURL: pdfURL,
                selection: $selection,
                isSelectionMode: true
            )
            .padding(40)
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
    }
}

#Preview {
    if let pdfURL = Bundle.main.url(forResource: "To Where She Flies - Columbina Trailer - HoyoMix", withExtension: "pdf") {
        BarSelectionView(
            pdfURL: pdfURL,
            pieceTitle: "Chopin — Nocturne Op.9 No.2",
            selection: .constant(.chopinBars12_14),
            onConfirm: { print("Confirmed") },
            onCancel: { print("Cancelled") }
        )
        .frame(width: 1024, height: 768)
    }
}
