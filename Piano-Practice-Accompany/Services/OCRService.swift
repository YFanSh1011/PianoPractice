import Foundation
import Vision
import PDFKit
import UIKit
import CoreGraphics

struct OCRTempoResult {
    let bpm: Int
    let source: String
}

enum OCRService {

    // MARK: - Tuning (keep on-device memory bounded)

    private static let maxBarOCRPages = 30
    private static let barOCRScale: CGFloat = 1.5
    private static let tempoOCRScale: CGFloat = 2.0

    // MARK: - Tempo OCR

    private static let italianTempoMarks: [String: Int] = [
        "largo": 50, "lento": 55, "adagio": 66, "andante": 80,
        "andantino": 88, "moderato": 108, "allegretto": 116,
        "allegro": 132, "vivace": 160, "presto": 180, "prestissimo": 200
    ]

    static func detectTempo(in pdfFilename: String) async -> OCRTempoResult? {
        await Task.detached(priority: .utility) { () -> OCRTempoResult? in
            guard let doc = PDFFileManager.shared.document(for: pdfFilename),
                  let page = doc.page(at: 0) else { return nil }
            var result: OCRTempoResult?
            autoreleasepool {
                let image = renderPage(page, scale: tempoOCRScale)
                guard let cropped = cropTop(of: image, ratio: 0.15) else { return }
                let strings = recognizeTextSync(image: cropped,
                                                accurate: true,
                                                languageCorrection: false)
                result = extractTempoCandidate(from: strings)
            }
            return result
        }.value
    }

    static func extractTempoCandidate(from strings: [String]) -> OCRTempoResult? {
        let markRegex = try? NSRegularExpression(pattern: "=\\s*(\\d{2,3})", options: [])
        for s in strings {
            let range = NSRange(s.startIndex..., in: s)
            if let match = markRegex?.firstMatch(in: s, options: [], range: range),
               let bpmRange = Range(match.range(at: 1), in: s),
               let bpm = Int(s[bpmRange]), bpm >= 30, bpm <= 240 {
                return OCRTempoResult(bpm: bpm, source: s)
            }
        }
        for s in strings {
            let lowered = s.lowercased()
            for (term, bpm) in italianTempoMarks {
                if lowered.contains(term) {
                    return OCRTempoResult(bpm: bpm, source: s)
                }
            }
        }
        return nil
    }

    // MARK: - Bar-number OCR

    static func detectBarNumbers(in pdfFilename: String) async -> [BarNumberMapEntry] {
        await Task.detached(priority: .utility) { () -> [BarNumberMapEntry] in
            guard let doc = PDFFileManager.shared.document(for: pdfFilename) else { return [] }
            var entries: [BarNumberMapEntry] = []
            let pageLimit = min(doc.pageCount, maxBarOCRPages)

            for pageIndex in 0..<pageLimit {
                autoreleasepool {
                    guard let page = doc.page(at: pageIndex) else { return }
                    let pageSize = page.bounds(for: .mediaBox).size
                    let image = renderPage(page, scale: barOCRScale)
                    guard let cg = image.cgImage else { return }
                    let imageSize = CGSize(width: image.size.width, height: image.size.height)

                    let request = VNRecognizeTextRequest()
                    // .fast is sufficient for isolated numerals and ~3x cheaper.
                    request.recognitionLevel = .fast
                    request.usesLanguageCorrection = false
                    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
                    try? handler.perform([request])

                    let observations = request.results ?? []
                    for obs in observations {
                        guard let candidate = obs.topCandidates(1).first else { continue }
                        let raw = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard let number = Int(raw), number >= 1, number <= 999 else { continue }
                        let bbox = obs.boundingBox
                        if bbox.height > 0.04 { continue }
                        if bbox.minX > 0.30 { continue }
                        let centerImg = CGPoint(x: bbox.midX * imageSize.width,
                                                y: bbox.midY * imageSize.height)
                        let pdfX = (centerImg.x / imageSize.width) * pageSize.width
                        let pdfY = (centerImg.y / imageSize.height) * pageSize.height
                        entries.append(BarNumberMapEntry(
                            pageIndex: pageIndex,
                            barNumber: number,
                            position: CGPoint(x: pdfX, y: pdfY)
                        ))
                    }
                }
            }
            return entries
        }.value
    }

    // MARK: - Naming helper

    /// Returns the min/max bar numbers detected within the given bounds by
    /// OCR, or nil if the bar map has no matches.
    static func barRange(for bounds: [SegmentBounds], in piece: Piece) -> (Int, Int)? {
        var nums: [Int] = []
        for b in bounds {
            let pad: CGFloat = 20
            let expanded = b.rect.insetBy(dx: -pad, dy: -pad)
            let onPage = piece.barNumberMap.filter { $0.pageIndex == b.pageIndex }
            for entry in onPage {
                if expanded.contains(entry.position) {
                    nums.append(entry.barNumber)
                }
            }
        }
        guard let minNum = nums.min(), let maxNum = nums.max() else { return nil }
        return (minNum, maxNum)
    }

    static func nameForBounds(_ bounds: [SegmentBounds],
                              in piece: Piece,
                              fallbackIndex: Int) -> String {
        if let (minNum, maxNum) = barRange(for: bounds, in: piece) {
            return minNum == maxNum ? "Bar \(minNum)" : "Bars \(minNum)-\(maxNum)"
        }
        let firstPage = bounds.first?.pageIndex ?? 0
        return "Page \(firstPage + 1) segment \(fallbackIndex)"
    }

    // MARK: - Helpers

    private static func renderPage(_ page: PDFPage, scale: CGFloat) -> UIImage {
        let bounds = page.bounds(for: .mediaBox)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1  // we've already scaled via `scale`, so 1:1 pixels
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            UIColor.white.set()
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.cgContext.saveGState()
            ctx.cgContext.translateBy(x: 0, y: size.height)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: ctx.cgContext)
            ctx.cgContext.restoreGState()
        }
    }

    private static func cropTop(of image: UIImage, ratio: CGFloat) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let topHeight = CGFloat(cg.height) * ratio
        let rect = CGRect(x: 0, y: 0, width: cg.width, height: Int(topHeight))
        guard let cropped = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }

    private static func recognizeTextSync(image: UIImage,
                                          accurate: Bool,
                                          languageCorrection: Bool) -> [String] {
        guard let cg = image.cgImage else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = accurate ? .accurate : .fast
        request.usesLanguageCorrection = languageCorrection
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try? handler.perform([request])
        let observations = request.results ?? []
        return observations.compactMap { $0.topCandidates(1).first?.string }
    }
}
