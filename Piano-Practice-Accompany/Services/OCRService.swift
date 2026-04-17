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

    // MARK: - Tempo OCR

    private static let italianTempoMarks: [String: Int] = [
        "largo": 50, "lento": 55, "adagio": 66, "andante": 80,
        "andantino": 88, "moderato": 108, "allegretto": 116,
        "allegro": 132, "vivace": 160, "presto": 180, "prestissimo": 200
    ]

    static func detectTempo(in pdfFilename: String) async -> OCRTempoResult? {
        guard let doc = PDFFileManager.shared.document(for: pdfFilename),
              let page = doc.page(at: 0) else { return nil }
        let image = renderPage(page, scale: 2.0)
        guard let cropped = cropTop(of: image, ratio: 0.15) else { return nil }
        let strings = await recognizeText(in: cropped, accurate: true, languageCorrection: false)
        return extractTempoCandidate(from: strings)
    }

    static func extractTempoCandidate(from strings: [String]) -> OCRTempoResult? {
        // Metronome mark pattern: "= 76", "=120", "♩=76"
        let markRegex = try? NSRegularExpression(pattern: "=\\s*(\\d{2,3})", options: [])
        for s in strings {
            let range = NSRange(s.startIndex..., in: s)
            if let match = markRegex?.firstMatch(in: s, options: [], range: range),
               let bpmRange = Range(match.range(at: 1), in: s),
               let bpm = Int(s[bpmRange]), bpm >= 30, bpm <= 240 {
                return OCRTempoResult(bpm: bpm, source: s)
            }
        }
        // Italian terms — combined lowercase scan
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
        guard let doc = PDFFileManager.shared.document(for: pdfFilename) else { return [] }
        var entries: [BarNumberMapEntry] = []

        for pageIndex in 0..<doc.pageCount {
            guard let page = doc.page(at: pageIndex) else { continue }
            let pageSize = page.bounds(for: .mediaBox).size
            let scale: CGFloat = 2.0
            let image = renderPage(page, scale: scale)
            let pageEntries = await recognizeBarNumbers(image: image,
                                                       pageSize: pageSize,
                                                       scale: scale,
                                                       pageIndex: pageIndex)
            entries.append(contentsOf: pageEntries)
        }
        return entries
    }

    private static func recognizeBarNumbers(image: UIImage,
                                            pageSize: CGSize,
                                            scale: CGFloat,
                                            pageIndex: Int) async -> [BarNumberMapEntry] {
        guard let cg = image.cgImage else { return [] }
        let imageSize = CGSize(width: image.size.width, height: image.size.height)

        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: [])
                    return
                }
                var results: [BarNumberMapEntry] = []
                for obs in observations {
                    guard let candidate = obs.topCandidates(1).first else { continue }
                    let raw = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard let number = Int(raw), number >= 1, number <= 999 else { continue }

                    // Vision bbox is normalized, bottom-left origin of the image.
                    let bbox = obs.boundingBox
                    let heightRatio = bbox.height
                    // Bar numbers tend to be small text.
                    if heightRatio > 0.04 { continue }

                    // Left-positioned filter (<30% of page width)
                    if bbox.minX > 0.30 { continue }

                    // Compute center in image pixel space
                    let centerImg = CGPoint(x: (bbox.midX) * imageSize.width,
                                            y: (bbox.midY) * imageSize.height)
                    // Map to PDF coords (PDFKit uses bottom-left origin, same as Vision).
                    let pdfX = (centerImg.x / imageSize.width) * pageSize.width
                    let pdfY = (centerImg.y / imageSize.height) * pageSize.height
                    results.append(BarNumberMapEntry(
                        pageIndex: pageIndex,
                        barNumber: number,
                        position: CGPoint(x: pdfX, y: pdfY)
                    ))
                }
                continuation.resume(returning: results)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: [])
            }
        }
    }

    // MARK: - Naming helper

    /// Given a newly drawn rectangle, try to name it based on bar-number OCR.
    /// Uses PDF coordinate space (bottom-left origin).
    static func nameForBounds(_ bounds: [SegmentBounds],
                              in piece: Piece,
                              fallbackIndex: Int) -> String {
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
        if let minNum = nums.min(), let maxNum = nums.max() {
            if minNum == maxNum {
                return "Bar \(minNum)"
            }
            return "Bars \(minNum)-\(maxNum)"
        }
        let firstPage = bounds.first?.pageIndex ?? 0
        return "Page \(firstPage + 1) segment \(fallbackIndex)"
    }

    // MARK: - Helpers

    private static func renderPage(_ page: PDFPage, scale: CGFloat) -> UIImage {
        let bounds = page.bounds(for: .mediaBox)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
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

    private static func recognizeText(in image: UIImage,
                                      accurate: Bool,
                                      languageCorrection: Bool) async -> [String] {
        guard let cg = image.cgImage else { return [] }
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let strings = (request.results as? [VNRecognizedTextObservation] ?? [])
                    .compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: strings)
            }
            request.recognitionLevel = accurate ? .accurate : .fast
            request.usesLanguageCorrection = languageCorrection
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: [])
            }
        }
    }
}
