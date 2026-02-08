import Foundation

enum PDFFileManager {
    /// Directory for storing imported PDFs
    private static var pdfDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("PDFs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Copy a security-scoped URL (from file picker) into Documents/PDFs/.
    /// Returns the stored filename.
    static func copyPDF(from sourceURL: URL) throws -> String {
        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessing { sourceURL.stopAccessingSecurityScopedResource() } }

        let filename = sourceURL.lastPathComponent
        let destination = pdfDirectory.appendingPathComponent(filename)

        // If a file with the same name already exists, remove it first
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destination)
        return filename
    }

    /// Resolve a `pdfFileName` to a URL.
    /// Checks Documents/PDFs/ first, then falls back to Bundle.main.
    static func resolveURL(for pdfFileName: String?) -> URL? {
        guard let fileName = pdfFileName, !fileName.isEmpty else { return nil }

        // 1. Check Documents/PDFs/
        let docsPath = pdfDirectory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: docsPath.path) {
            return docsPath
        }

        // 2. Fallback to app bundle
        let name = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let bundleURL = Bundle.main.url(forResource: name, withExtension: ext) {
            return bundleURL
        }

        return nil
    }

    /// Parse a PDF filename to extract composer/title hints.
    /// Splits on " - " separators: "Composer - Title - Extra.pdf" → (composer, title)
    static func parseFilename(_ filename: String) -> (composer: String, title: String) {
        let name = (filename as NSString).deletingPathExtension
        let parts = name.components(separatedBy: " - ")
        switch parts.count {
        case 0:
            return ("", "")
        case 1:
            return ("", parts[0].trimmingCharacters(in: .whitespaces))
        default:
            // Last part is typically extra info (arranger, source), first is title or composer
            // Convention: "Title - Subtitle - Composer/Source" or "Composer - Title"
            // We'll use: first part = title, second part = composer (user can swap)
            let title = parts[0].trimmingCharacters(in: .whitespaces)
            let composer = parts[1].trimmingCharacters(in: .whitespaces)
            return (composer: composer, title: title)
        }
    }
}
