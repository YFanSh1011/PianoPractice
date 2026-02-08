import SwiftUI
import PDFKit

/// Overlay that draws detected bar boundaries on a PDF and handles tap selection
struct DetectedBarOverlay: View {
    let detectedBars: [DetectedBar]
    let pdfPage: PDFPage
    let viewSize: CGSize
    @Binding var selectedRange: ClosedRange<Int>?
    var onSelectionChanged: ((BarSelection?) -> Void)?

    /// First tap sets the anchor; second tap completes the range
    @State private var anchorBar: Int? = nil
    @State private var tooltipBar: Int? = nil

    var body: some View {
        GeometryReader { geometry in
            let pageBounds = pdfPage.bounds(for: .mediaBox)
            let fitting = fitRect(pageBounds.size, into: geometry.size)

            ZStack {
                // Bar rectangles
                ForEach(detectedBars) { bar in
                    let viewRect = pdfRectToView(
                        bar.pdfRect,
                        pageBounds: pageBounds,
                        fitting: fitting
                    )

                    let isSelected = isBarSelected(bar.barNumber)
                    let isAnchor = anchorBar == bar.barNumber

                    Rectangle()
                        .fill(isSelected ? DesignTokens.Colors.accentPrimary.opacity(0.18) : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .strokeBorder(
                                    isAnchor ? DesignTokens.Colors.accentPrimary :
                                    isSelected ? DesignTokens.Colors.accentPrimary.opacity(0.6) :
                                    bar.confidence < 0.5 ? DesignTokens.Colors.textMuted.opacity(0.3) :
                                    DesignTokens.Colors.textMuted.opacity(0.15),
                                    style: bar.confidence < 0.5 ?
                                        StrokeStyle(lineWidth: 1, dash: [4, 3]) :
                                        StrokeStyle(lineWidth: isSelected ? 2 : 1)
                                )
                        )
                        .frame(width: viewRect.width, height: viewRect.height)
                        .position(x: viewRect.midX, y: viewRect.midY)
                        .onTapGesture {
                            handleTap(bar.barNumber)
                        }
                        .onLongPressGesture(minimumDuration: 0.4) {
                            tooltipBar = tooltipBar == bar.barNumber ? nil : bar.barNumber
                        }

                    // Bar number tooltip
                    if tooltipBar == bar.barNumber {
                        Text("Bar \(bar.barNumber)")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 11))
                            .foregroundColor(DesignTokens.Colors.textInverted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(DesignTokens.Colors.textPrimary.opacity(0.85))
                            .cornerRadius(4)
                            .position(x: viewRect.midX, y: viewRect.minY - 14)
                    }
                }
            }
        }
    }

    // MARK: - Selection Logic

    private func isBarSelected(_ barNumber: Int) -> Bool {
        if let range = selectedRange {
            return range.contains(barNumber)
        }
        return anchorBar == barNumber
    }

    private func handleTap(_ barNumber: Int) {
        tooltipBar = nil

        if let anchor = anchorBar {
            // Second tap — complete range
            let start = min(anchor, barNumber)
            let end = max(anchor, barNumber)
            selectedRange = start...end
            anchorBar = nil
            notifySelectionChanged()
        } else if let currentRange = selectedRange, currentRange.contains(barNumber) {
            // Tap on already-selected bar — clear selection
            selectedRange = nil
            anchorBar = nil
            notifySelectionChanged()
        } else {
            // First tap — set anchor
            anchorBar = barNumber
            selectedRange = nil
        }
    }

    private func notifySelectionChanged() {
        guard let range = selectedRange else {
            onSelectionChanged?(nil)
            return
        }

        // Find the bars in the selected range and group by staff system
        let selectedBars = detectedBars.filter { range.contains($0.barNumber) }
        guard !selectedBars.isEmpty else {
            onSelectionChanged?(nil)
            return
        }

        let grouped = Dictionary(grouping: selectedBars, by: \.systemIndex)
        let regions = grouped.sorted(by: { $0.key < $1.key }).map { (_, systemBars) -> BarSelection.SelectionRegion in
            let minX = systemBars.map(\.pdfRect.minX).min()!
            let minY = systemBars.map(\.pdfRect.minY).min()!
            let maxX = systemBars.map(\.pdfRect.maxX).max()!
            let maxY = systemBars.map(\.pdfRect.maxY).max()!
            return BarSelection.SelectionRegion(
                pageIndex: systemBars[0].pageIndex,
                x: minX,
                y: minY,
                width: maxX - minX,
                height: maxY - minY
            )
        }

        let selection = BarSelection(
            regions: regions,
            startBar: range.lowerBound,
            endBar: range.upperBound
        )
        onSelectionChanged?(selection)
    }

    // MARK: - Coordinate Conversion

    /// How the PDF page fits in the view (aspect-fit)
    private struct FittingInfo {
        let scale: CGFloat
        let offsetX: CGFloat
        let offsetY: CGFloat
    }

    private func fitRect(_ pageSize: CGSize, into viewSize: CGSize) -> FittingInfo {
        let scaleX = viewSize.width / pageSize.width
        let scaleY = viewSize.height / pageSize.height
        let scale = min(scaleX, scaleY)

        let renderedWidth = pageSize.width * scale
        let renderedHeight = pageSize.height * scale

        let offsetX = (viewSize.width - renderedWidth) / 2
        let offsetY = (viewSize.height - renderedHeight) / 2

        return FittingInfo(scale: scale, offsetX: offsetX, offsetY: offsetY)
    }

    /// Convert a PDF rect (origin bottom-left) to view rect (origin top-left)
    private func pdfRectToView(_ pdfRect: CGRect, pageBounds: CGRect, fitting: FittingInfo) -> CGRect {
        // PDF has origin at bottom-left; view has origin at top-left
        let viewX = fitting.offsetX + pdfRect.origin.x * fitting.scale
        let viewY = fitting.offsetY + (pageBounds.height - pdfRect.origin.y - pdfRect.height) * fitting.scale
        let viewWidth = pdfRect.width * fitting.scale
        let viewHeight = pdfRect.height * fitting.scale

        return CGRect(x: viewX, y: viewY, width: viewWidth, height: viewHeight)
    }
}

/// Quick action buttons for detected bar selection
struct DetectedBarActions: View {
    let detectedBars: [DetectedBar]
    @Binding var selectedRange: ClosedRange<Int>?
    var onSelectionChanged: ((BarSelection?) -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            if let range = selectedRange {
                Text("Bars \(range.lowerBound)–\(range.upperBound)")
                    .font(.custom(DesignTokens.Typography.fontInterface, size: 14))
                    .fontWeight(.medium)
                    .foregroundColor(DesignTokens.Colors.accentPrimary)
            }

            Spacer()

            if selectedRange != nil {
                Button(action: {
                    selectedRange = nil
                    onSelectionChanged?(nil)
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12))
                        Text("Clear")
                            .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                    }
                    .foregroundColor(DesignTokens.Colors.textMuted)
                }
            }

            if let first = detectedBars.first?.barNumber,
               let last = detectedBars.last?.barNumber,
               selectedRange != first...last {
                Button(action: {
                    selectedRange = first...last
                    onSelectionChanged?(nil) // Will be recomputed
                }) {
                    Text("Select All")
                        .font(.custom(DesignTokens.Typography.fontInterface, size: 13))
                        .foregroundColor(DesignTokens.Colors.textSecondary)
                }
            }
        }
    }
}
