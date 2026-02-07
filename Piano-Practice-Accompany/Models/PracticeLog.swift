import Foundation

/// Represents practice progress states
enum ProgressState: String, CaseIterable, Codable {
    case new = "New"
    case learning = "Learning"
    case stable = "Stable"
    case mastered = "Mastered"
}

/// Represents a practice log entry
struct PracticeLogEntry: Identifiable, Codable {
    let id: UUID
    let pieceId: UUID
    let date: Date
    let barsRange: String
    let tempo: Int
    let outcome: String // "Clean", "Mixed", "Fail"

    init(id: UUID = UUID(), pieceId: UUID, date: Date, barsRange: String, tempo: Int, outcome: String) {
        self.id = id
        self.pieceId = pieceId
        self.date = date
        self.barsRange = barsRange
        self.tempo = tempo
        self.outcome = outcome
    }

    var dateText: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
    }

    var detailText: String {
        "\(barsRange) @ \(tempo) BPM"
    }
}

/// Represents piece progress statistics
struct PieceProgress: Codable {
    let pieceId: UUID
    let totalBars: Int
    var newBars: Int
    var learningBars: Int
    var stableBars: Int
    var masteredBars: Int

    var summaryText: String {
        "\(totalBars) bars total"
    }

    init(pieceId: UUID, totalBars: Int, newBars: Int = 0, learningBars: Int = 0, stableBars: Int = 0, masteredBars: Int = 0) {
        self.pieceId = pieceId
        self.totalBars = totalBars
        self.newBars = newBars
        self.learningBars = learningBars
        self.stableBars = stableBars
        self.masteredBars = masteredBars
    }
}

// MARK: - Mock Data
extension PracticeLogEntry {
    // Note: pieceId references MusicPiece.chopinNocturne.id which needs to be consistent
    // For mock data, we'll use a hardcoded UUID
    private static let chopinNocturneId = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    static let mock1 = PracticeLogEntry(
        pieceId: chopinNocturneId,
        date: Date(),
        barsRange: "Bars 12–14",
        tempo: 68,
        outcome: "Clean"
    )

    static let mock2 = PracticeLogEntry(
        pieceId: chopinNocturneId,
        date: Date(),
        barsRange: "Bars 28–32",
        tempo: 60,
        outcome: "Mixed"
    )

    static let mock3 = PracticeLogEntry(
        pieceId: chopinNocturneId,
        date: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
        barsRange: "Bars 4–6",
        tempo: 72,
        outcome: "Clean"
    )

    static let mockEntries: [PracticeLogEntry] = [.mock1, .mock2, .mock3]
}

extension PieceProgress {
    private static let chopinNocturneId = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    static let chopinProgress = PieceProgress(
        pieceId: chopinNocturneId,
        totalBars: 64,
        newBars: 18,
        learningBars: 22,
        stableBars: 16,
        masteredBars: 8
    )
}
