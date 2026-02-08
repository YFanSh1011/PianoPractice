import Foundation
import CoreGraphics

enum SeedData {
    // No seed data — users start with an empty library and add their own pieces
    static var pieces: [MusicPiece] { [] }
    static var practiceLogEntries: [PracticeLogEntry] { [] }
    static var savedSelections: [SavedSelection] { [] }
}
