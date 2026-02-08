import SwiftUI
import PDFKit

/// Piece setup screen for configuring total bars and target BPM
struct PieceSetupView: View {
    let piece: MusicPiece
    @State private var totalBars: String = "64"
    @State private var targetBPM: String = "132"
    @State private var isDetectingBars = false
    @State private var detectedBarCount: Int? = nil

    var onSave: (Int, Int?) -> Void = { _, _ in }
    var onCancel: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            // Left content - piece info and fields
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                // Piece title
                Text(piece.fullTitle)
                    .font(.custom(DesignTokens.Typography.fontPrimary, size: 32))
                    .kerning(0.5)
                    .lineSpacing(1.4 * 32 - 32)
                    .foregroundColor(DesignTokens.Colors.textPrimary)

                // Input fields
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                    // Total bars field
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                        HStack(spacing: 8) {
                            Text("Total bars")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                                .kerning(0.2)
                                .foregroundColor(DesignTokens.Colors.textSecondary)

                            if isDetectingBars {
                                ProgressView()
                                    .scaleEffect(0.7)
                            } else if detectedBarCount != nil {
                                Text("(auto-detected)")
                                    .font(.custom(DesignTokens.Typography.fontInterface, size: 12))
                                    .foregroundColor(DesignTokens.Colors.textMuted)
                            }
                        }

                        TextField("64", text: $totalBars)
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                            .foregroundColor(DesignTokens.Colors.textPrimary)
                            .padding(.horizontal, 16)
                            .frame(width: 200, height: 48)
                            .background(Color.clear)
                            .cornerRadius(DesignTokens.Radius.md)
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                            )
                            .keyboardType(.numberPad)
                    }

                    // Target BPM field
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                        Text("Target BPM")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                            .kerning(0.2)
                            .foregroundColor(DesignTokens.Colors.textSecondary)

                        HStack(spacing: DesignTokens.Spacing.md) {
                            TextField("132", text: $targetBPM)
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 16))
                                .foregroundColor(DesignTokens.Colors.textPrimary)
                                .padding(.horizontal, 16)
                                .frame(width: 120, height: 48)
                                .background(Color.clear)
                                .cornerRadius(DesignTokens.Radius.md)
                                .overlay(
                                    RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                                        .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
                                )
                                .keyboardType(.numberPad)

                            Text("optional")
                                .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                                .foregroundColor(DesignTokens.Colors.textMuted)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // Right content - actions
            VStack(spacing: DesignTokens.Spacing.md) {
                // Save button
                Button(action: {
                    let bars = Int(totalBars) ?? 64
                    let bpm = Int(targetBPM)
                    onSave(bars, bpm)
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

                // Cancel link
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
        .onAppear {
            // Pre-fill from existing piece data
            if let existing = piece.totalBars {
                totalBars = "\(existing)"
            }
            if let existing = piece.targetBPM {
                targetBPM = "\(existing)"
            }

            // Auto-detect total bars from PDF if available
            autoDetectTotalBars()
        }
    }

    private func autoDetectTotalBars() {
        // Only auto-detect if the user hasn't already set totalBars
        guard piece.totalBars == nil else { return }

        guard let url = PDFFileManager.resolveURL(for: piece.pdfFileName),
              let pdfDocument = PDFDocument(url: url) else { return }

        isDetectingBars = true
        Task {
            let result = await BarDetector.detect(pdfDocument: pdfDocument)
            await MainActor.run {
                isDetectingBars = false
                if result.totalBars > 0 {
                    detectedBarCount = result.totalBars
                    totalBars = "\(result.totalBars)"
                }
            }
        }
    }
}

#Preview {
    PieceSetupView(
        piece: .chopinNocturne,
        onSave: { bars, bpm in
            print("Save: \(bars) bars, BPM: \(bpm?.description ?? "none")")
        },
        onCancel: {
            print("Cancel tapped")
        }
    )
    .frame(width: 1024, height: 768)
}
