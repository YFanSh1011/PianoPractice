import Foundation
import PDFKit
import UIKit

enum PDFFileError: Error {
    case copyFailed
    case sourceUnreadable
}

final class PDFFileManager {
    static let shared = PDFFileManager()

    private init() {}

    /// Copies a picked PDF into the app's sandbox under a stable UUID filename.
    /// Returns the stored filename (not the full path) — we store just the filename in `Piece`.
    func importPDF(from source: URL) throws -> String {
        let needsAccess = source.startAccessingSecurityScopedResource()
        defer { if needsAccess { source.stopAccessingSecurityScopedResource() } }

        let filename = "\(UUID().uuidString).pdf"
        let dest = PersistenceService.pdfDirectory.appendingPathComponent(filename)

        do {
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: source, to: dest)
        } catch {
            throw PDFFileError.copyFailed
        }

        return filename
    }

    func url(for filename: String) -> URL {
        PersistenceService.pdfDirectory.appendingPathComponent(filename)
    }

    func document(for filename: String) -> PDFDocument? {
        PDFDocument(url: url(for: filename))
    }

    func deletePDF(filename: String) {
        let path = url(for: filename)
        try? FileManager.default.removeItem(at: path)
    }

    /// Renders the first page of a PDF as a thumbnail.
    func thumbnail(for filename: String, size: CGSize) -> UIImage? {
        guard let doc = document(for: filename), let page = doc.page(at: 0) else { return nil }
        return page.thumbnail(of: size, for: .mediaBox)
    }

    /// Cleans up a PDF-derived piece name.
    func suggestedPieceName(from source: URL) -> String {
        let raw = source.deletingPathExtension().lastPathComponent
        return raw.replacingOccurrences(of: "_", with: " ")
                  .replacingOccurrences(of: "-", with: " ")
                  .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
