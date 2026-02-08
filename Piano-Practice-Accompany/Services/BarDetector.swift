import Foundation
import PDFKit
import Accelerate
import CoreGraphics

/// A detected bar region in a PDF page
struct DetectedBar: Identifiable {
    let id = UUID()
    let pageIndex: Int
    let barNumber: Int
    let pdfRect: CGRect
    let systemIndex: Int
    let confidence: Double
}

/// Result of bar detection across a PDF document
struct BarDetectionResult {
    let bars: [DetectedBar]
    let totalBars: Int
    let systemCount: Int
    let warnings: [String]
}

/// Detects bar lines in scanned PDF sheet music using image processing
enum BarDetector {

    // MARK: - Public API

    /// Detect bars across all pages of a PDF document
    static func detect(pdfDocument: PDFDocument) async -> BarDetectionResult {
        var allBars: [DetectedBar] = []
        var totalSystems = 0
        var warnings: [String] = []
        var globalBarNumber = 1

        for pageIndex in 0..<pdfDocument.pageCount {
            guard let page = pdfDocument.page(at: pageIndex) else { continue }

            let pageResult = detectBarsOnPage(page, pageIndex: pageIndex, startBarNumber: globalBarNumber)
            allBars.append(contentsOf: pageResult.bars)
            totalSystems += pageResult.systemCount
            warnings.append(contentsOf: pageResult.warnings)
            globalBarNumber += pageResult.bars.count
        }

        return BarDetectionResult(
            bars: allBars,
            totalBars: allBars.count,
            systemCount: totalSystems,
            warnings: warnings
        )
    }

    /// Detect bars on a single PDF page
    static func detectBarsOnPage(_ page: PDFPage, pageIndex: Int, startBarNumber: Int = 1) -> BarDetectionResult {
        let pageBounds = page.bounds(for: .mediaBox)

        // Render at 2x for better detection on scanned pages
        let scale: CGFloat = 2.0
        let renderWidth = Int(pageBounds.width * scale)
        let renderHeight = Int(pageBounds.height * scale)

        guard renderWidth > 0, renderHeight > 0,
              let cgImage = renderPageToImage(page, width: renderWidth, height: renderHeight) else {
            return BarDetectionResult(bars: [], totalBars: 0, systemCount: 0,
                                      warnings: ["Page \(pageIndex + 1): failed to render"])
        }

        // Convert to grayscale buffer
        guard var grayscale = toGrayscale(cgImage) else {
            return BarDetectionResult(bars: [], totalBars: 0, systemCount: 0,
                                      warnings: ["Page \(pageIndex + 1): grayscale conversion failed"])
        }
        defer { grayscale.data.deallocate() }

        // Binarize with adaptive threshold
        var binary = binarize(&grayscale)
        defer { binary.data.deallocate() }

        // Detect staff systems via horizontal projection
        let systems = detectStaffSystems(&binary, imageWidth: renderWidth, imageHeight: renderHeight)

        if systems.isEmpty {
            return BarDetectionResult(bars: [], totalBars: 0, systemCount: 0,
                                      warnings: ["Page \(pageIndex + 1): no staff systems found"])
        }

        // Detect bar lines within each system
        var detectedBars: [DetectedBar] = []
        var warnings: [String] = []
        var barNumber = startBarNumber

        for (systemIdx, system) in systems.enumerated() {
            let barLines = detectBarLines(&binary, system: system, imageWidth: renderWidth)

            if barLines.count < 2 {
                warnings.append("Page \(pageIndex + 1), system \(systemIdx + 1): insufficient bar lines detected")
                continue
            }

            // Create bar regions between consecutive bar lines
            for i in 0..<(barLines.count - 1) {
                let leftX = barLines[i]
                let rightX = barLines[i + 1]
                let barWidth = CGFloat(rightX - leftX)

                // Skip very narrow regions (likely double bar lines or artifacts)
                if barWidth < CGFloat(renderWidth) * 0.02 {
                    continue
                }

                // Convert pixel rect to PDF coordinates
                let pixelRect = CGRect(
                    x: CGFloat(leftX),
                    y: CGFloat(system.topY),
                    width: barWidth,
                    height: CGFloat(system.bottomY - system.topY)
                )
                let pdfRect = pixelRectToPDF(pixelRect, pageWidth: pageBounds.width, pageHeight: pageBounds.height,
                                              renderWidth: renderWidth, renderHeight: renderHeight)

                let confidence = computeConfidence(barWidth: barWidth, averageBarWidth: CGFloat(renderWidth) / CGFloat(max(barLines.count - 1, 1)))

                detectedBars.append(DetectedBar(
                    pageIndex: pageIndex,
                    barNumber: barNumber,
                    pdfRect: pdfRect,
                    systemIndex: systemIdx,
                    confidence: confidence
                ))
                barNumber += 1
            }
        }

        return BarDetectionResult(
            bars: detectedBars,
            totalBars: detectedBars.count,
            systemCount: systems.count,
            warnings: warnings
        )
    }

    // MARK: - Image Rendering

    private static func renderPageToImage(_ page: PDFPage, width: Int, height: Int) -> CGImage? {
        let size = CGSize(width: width, height: height)
        // PDFPage.thumbnail renders at the requested size
        let image = page.thumbnail(of: size, for: .mediaBox)
        return image.cgImage
    }

    // MARK: - Grayscale Conversion

    private static func toGrayscale(_ image: CGImage) -> GrayscaleBuffer? {
        let width = image.width
        let height = image.height

        // Create ARGB buffer from CGImage
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width * 4,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
              ) else { return nil }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let argbData = context.data else { return nil }

        // Set up vImage buffers
        var srcBuffer = vImage_Buffer(
            data: argbData,
            height: vImagePixelCount(height),
            width: vImagePixelCount(width),
            rowBytes: width * 4
        )

        let grayData = UnsafeMutablePointer<UInt8>.allocate(capacity: width * height)
        var grayBuffer = vImage_Buffer(
            data: grayData,
            height: vImagePixelCount(height),
            width: vImagePixelCount(width),
            rowBytes: width
        )

        // Extract just the red channel as a rough luminance proxy
        // For scanned sheet music (mostly black on white), any single channel works well
        let error = vImageExtractChannel_ARGB8888(&srcBuffer, &grayBuffer, 1, vImage_Flags(kvImageNoFlags))
        guard error == kvImageNoError else {
            grayData.deallocate()
            return nil
        }

        return GrayscaleBuffer(data: grayData, width: width, height: height)
    }

    // MARK: - Binarization

    /// Adaptive threshold binarization: pixels darker than local mean become 0 (black), rest 255 (white)
    private static func binarize(_ gray: inout GrayscaleBuffer) -> GrayscaleBuffer {
        let width = gray.width
        let height = gray.height
        let binaryData = UnsafeMutablePointer<UInt8>.allocate(capacity: width * height)

        // Use a block-based adaptive threshold
        let blockSize = max(width / 16, 31) | 1 // Ensure odd
        let halfBlock = blockSize / 2
        let threshold: Int = 20 // Bias below local mean to count as "ink"

        // Compute integral image for fast local mean
        let integral = UnsafeMutablePointer<Int>.allocate(capacity: width * height)
        defer { integral.deallocate() }

        for y in 0..<height {
            var rowSum = 0
            for x in 0..<width {
                let idx = y * width + x
                rowSum += Int(gray.data[idx])
                if y == 0 {
                    integral[idx] = rowSum
                } else {
                    integral[idx] = integral[(y - 1) * width + x] + rowSum
                }
            }
        }

        for y in 0..<height {
            for x in 0..<width {
                let x0 = max(x - halfBlock, 0)
                let y0 = max(y - halfBlock, 0)
                let x1 = min(x + halfBlock, width - 1)
                let y1 = min(y + halfBlock, height - 1)

                let count = (x1 - x0 + 1) * (y1 - y0 + 1)

                // Sum from integral image
                var sum = integral[y1 * width + x1]
                if x0 > 0 { sum -= integral[y1 * width + (x0 - 1)] }
                if y0 > 0 { sum -= integral[(y0 - 1) * width + x1] }
                if x0 > 0 && y0 > 0 { sum += integral[(y0 - 1) * width + (x0 - 1)] }

                let localMean = sum / count
                let idx = y * width + x
                let pixelValue = Int(gray.data[idx])

                // Pixel is "ink" (black) if darker than local mean minus threshold
                binaryData[idx] = (pixelValue < localMean - threshold) ? 0 : 255
            }
        }

        return GrayscaleBuffer(data: binaryData, width: width, height: height)
    }

    // MARK: - Staff System Detection

    /// A staff system region (a grand staff = treble + bass clef)
    struct StaffSystem {
        let topY: Int
        let bottomY: Int
    }

    /// Detect staff systems using horizontal projection profile
    private static func detectStaffSystems(_ binary: inout GrayscaleBuffer, imageWidth: Int, imageHeight: Int) -> [StaffSystem] {
        // Horizontal projection: count black pixels per row
        var projection = [Int](repeating: 0, count: imageHeight)
        for y in 0..<imageHeight {
            var count = 0
            for x in 0..<imageWidth {
                if binary.data[y * imageWidth + x] == 0 {
                    count += 1
                }
            }
            projection[y] = count
        }

        // Staff lines have high horizontal density — find rows where >25% of width is black
        let staffLineThreshold = imageWidth / 4
        var staffLineRows: [Int] = []
        for y in 0..<imageHeight {
            if projection[y] > staffLineThreshold {
                staffLineRows.append(y)
            }
        }

        if staffLineRows.isEmpty { return [] }

        // Group consecutive staff line rows into individual lines
        var staffLines: [(top: Int, bottom: Int)] = []
        var groupStart = staffLineRows[0]
        var groupEnd = staffLineRows[0]

        for i in 1..<staffLineRows.count {
            if staffLineRows[i] - groupEnd <= 2 {
                // Continue current group
                groupEnd = staffLineRows[i]
            } else {
                staffLines.append((top: groupStart, bottom: groupEnd))
                groupStart = staffLineRows[i]
                groupEnd = staffLineRows[i]
            }
        }
        staffLines.append((top: groupStart, bottom: groupEnd))

        // Group staff lines into staves (5 lines each) then into systems
        // Piano grand staff = 2 staves of 5 lines = 10 lines
        // Look for clusters of 5 closely-spaced lines
        var staves: [(topY: Int, bottomY: Int)] = []
        var lineIdx = 0

        while lineIdx < staffLines.count {
            // Try to collect 5 lines for a staff
            if lineIdx + 4 < staffLines.count {
                let first = staffLines[lineIdx]
                let fifth = staffLines[lineIdx + 4]
                let span = fifth.bottom - first.top

                // Check if these 5 lines are reasonably spaced (within expected staff height)
                // Typical staff height is ~3-6% of page height
                let maxStaffHeight = imageHeight / 8
                let minStaffHeight = imageHeight / 40

                if span > minStaffHeight && span < maxStaffHeight {
                    // Verify roughly equal spacing between lines
                    let spacings = (0..<4).map { staffLines[lineIdx + $0 + 1].top - staffLines[lineIdx + $0].bottom }
                    let avgSpacing = spacings.reduce(0, +) / spacings.count
                    let spacingsOK = spacings.allSatisfy { abs($0 - avgSpacing) < avgSpacing / 2 + 2 }

                    if spacingsOK {
                        staves.append((topY: first.top, bottomY: fifth.bottom))
                        lineIdx += 5
                        continue
                    }
                }
            }
            lineIdx += 1
        }

        // Pair adjacent staves into grand staff systems
        var systems: [StaffSystem] = []
        var staveIdx = 0

        while staveIdx < staves.count {
            if staveIdx + 1 < staves.count {
                let gap = staves[staveIdx + 1].topY - staves[staveIdx].bottomY
                let staffHeight = staves[staveIdx].bottomY - staves[staveIdx].topY

                // If gap between two staves is less than ~2x a staff height, treat as grand staff
                if gap < staffHeight * 3 {
                    systems.append(StaffSystem(
                        topY: staves[staveIdx].topY,
                        bottomY: staves[staveIdx + 1].bottomY
                    ))
                    staveIdx += 2
                    continue
                }
            }
            // Single staff system (or unpaired)
            systems.append(StaffSystem(
                topY: staves[staveIdx].topY,
                bottomY: staves[staveIdx].bottomY
            ))
            staveIdx += 1
        }

        return systems
    }

    // MARK: - Bar Line Detection

    /// Detect vertical bar lines within a staff system region
    private static func detectBarLines(_ binary: inout GrayscaleBuffer, system: StaffSystem, imageWidth: Int) -> [Int] {
        let systemHeight = system.bottomY - system.topY
        guard systemHeight > 0 else { return [] }

        // Vertical projection: count black pixels per column within the system region
        var projection = [Int](repeating: 0, count: imageWidth)
        for x in 0..<imageWidth {
            var count = 0
            for y in system.topY...system.bottomY {
                if binary.data[y * imageWidth + x] == 0 {
                    count += 1
                }
            }
            projection[x] = count
        }

        // Bar lines are thin vertical features spanning most of the system height
        // Look for columns where >60% of the system height is black
        let barLineThreshold = systemHeight * 60 / 100
        var barLineCandidates: [Int] = []
        for x in 0..<imageWidth {
            if projection[x] > barLineThreshold {
                barLineCandidates.append(x)
            }
        }

        if barLineCandidates.isEmpty { return [] }

        // Group consecutive columns into individual bar line positions
        var barLinePositions: [Int] = []
        var groupStart = barLineCandidates[0]
        var groupEnd = barLineCandidates[0]

        for i in 1..<barLineCandidates.count {
            if barLineCandidates[i] - groupEnd <= 4 {
                // Close enough to be part of same bar line (handles thick lines, double bars)
                groupEnd = barLineCandidates[i]
            } else {
                // New bar line — record center of previous group
                barLinePositions.append((groupStart + groupEnd) / 2)
                groupStart = barLineCandidates[i]
                groupEnd = barLineCandidates[i]
            }
        }
        barLinePositions.append((groupStart + groupEnd) / 2)

        // Skip the leftmost bar line (system barline/brace) — it's typically within the first 15% of width
        let leftMarginCutoff = imageWidth * 15 / 100
        let filtered = barLinePositions.filter { $0 > leftMarginCutoff || barLinePositions.first == barLinePositions.last }

        // If we filtered everything, return originals minus the very first
        if filtered.isEmpty && barLinePositions.count > 1 {
            return Array(barLinePositions.dropFirst())
        }

        return filtered
    }

    // MARK: - Coordinate Conversion

    /// Convert pixel-space rect to PDF coordinate space (origin bottom-left)
    private static func pixelRectToPDF(_ pixelRect: CGRect, pageWidth: CGFloat, pageHeight: CGFloat,
                                        renderWidth: Int, renderHeight: Int) -> CGRect {
        let scaleX = pageWidth / CGFloat(renderWidth)
        let scaleY = pageHeight / CGFloat(renderHeight)

        // Pixel space has origin top-left; PDF space has origin bottom-left
        let pdfX = pixelRect.origin.x * scaleX
        let pdfY = pageHeight - (pixelRect.origin.y + pixelRect.height) * scaleY
        let pdfWidth = pixelRect.width * scaleX
        let pdfHeight = pixelRect.height * scaleY

        return CGRect(x: pdfX, y: pdfY, width: pdfWidth, height: pdfHeight)
    }

    // MARK: - Confidence

    private static func computeConfidence(barWidth: CGFloat, averageBarWidth: CGFloat) -> Double {
        guard averageBarWidth > 0 else { return 0.5 }
        let ratio = barWidth / averageBarWidth
        // Confidence is highest when bar width is close to average
        // Drops off for very narrow or very wide bars
        if ratio > 0.4 && ratio < 2.5 {
            return min(1.0, 1.0 - abs(1.0 - Double(ratio)) * 0.3)
        }
        return 0.3
    }
}

// MARK: - Internal Types

private struct GrayscaleBuffer {
    let data: UnsafeMutablePointer<UInt8>
    let width: Int
    let height: Int
}
