import Foundation

final class PersistenceService {
    private let fileName = "piano-practice-log.json"

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var dataURL: URL {
        documentsURL.appendingPathComponent(fileName)
    }

    static var pdfDirectory: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PDFs", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func save(_ data: PersistedData) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let encoded = try encoder.encode(data)
        try encoded.write(to: dataURL, options: .atomic)
    }

    func load() throws -> PersistedData {
        guard FileManager.default.fileExists(atPath: dataURL.path) else {
            return PersistedData(pieces: [], segments: [], sessions: [], attempts: [])
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let raw = try Data(contentsOf: dataURL)
        return try decoder.decode(PersistedData.self, from: raw)
    }

    func deleteAll() throws {
        if FileManager.default.fileExists(atPath: dataURL.path) {
            try FileManager.default.removeItem(at: dataURL)
        }
        let pdfDir = Self.pdfDirectory
        if FileManager.default.fileExists(atPath: pdfDir.path) {
            try? FileManager.default.removeItem(at: pdfDir)
        }
    }
}
