import Foundation

/// Represents a named bar selection that can be saved and reused
struct SavedSelection: Identifiable, Codable {
    let id: UUID
    let pieceId: UUID
    var name: String
    var barSelection: BarSelection
    var lastUsed: Date
    var createdDate: Date

    var barsRangeText: String {
        if let start = barSelection.startBar, let end = barSelection.endBar {
            return "Bars \(start)–\(end)"
        }
        return name
    }

    var lastUsedText: String {
        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.day], from: lastUsed, to: now)

        if let days = components.day {
            switch days {
            case 0: return "Today"
            case 1: return "Yesterday"
            case 2: return "2 days ago"
            case 3...6: return "\(days) days ago"
            case 7...13: return "1 week ago"
            case 14...20: return "2 weeks ago"
            case 21...27: return "3 weeks ago"
            default: return "A while ago"
            }
        }
        return "Recently"
    }

    init(id: UUID = UUID(), pieceId: UUID, name: String, barSelection: BarSelection, lastUsed: Date = Date(), createdDate: Date = Date()) {
        self.id = id
        self.pieceId = pieceId
        self.name = name
        self.barSelection = barSelection
        self.lastUsed = lastUsed
        self.createdDate = createdDate
    }
}

// MARK: - Mock Data
extension SavedSelection {
    static let chopinNocturneId = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    static let mock1 = SavedSelection(
        pieceId: chopinNocturneId,
        name: "Full Run-Through",
        barSelection: BarSelection(pageIndex: 0, x: 100, y: 100, width: 400, height: 600),
        lastUsed: Calendar.current.date(byAdding: .day, value: -2, to: Date())!
    )

    static let mock2 = SavedSelection(
        pieceId: chopinNocturneId,
        name: "Middle Section",
        barSelection: BarSelection(pageIndex: 0, x: 100, y: 300, width: 400, height: 200),
        lastUsed: Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    )

    static let mock3 = SavedSelection(
        pieceId: chopinNocturneId,
        name: "Opening Phrase",
        barSelection: BarSelection(pageIndex: 0, x: 100, y: 100, width: 400, height: 80),
        lastUsed: Calendar.current.date(byAdding: .day, value: -21, to: Date())!
    )

    static let mockSelections: [SavedSelection] = [.mock1, .mock2, .mock3]
}
