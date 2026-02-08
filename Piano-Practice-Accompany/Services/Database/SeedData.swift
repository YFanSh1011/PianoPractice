import Foundation
import CoreGraphics

enum SeedData {
    // Well-known UUIDs
    static let chopinId = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    static let bachId = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    static let debussyId = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!
    static let beethovenId = UUID(uuidString: "00000000-0000-0000-0000-000000000004")!
    static let satieId = UUID(uuidString: "00000000-0000-0000-0000-000000000005")!

    static var pieces: [MusicPiece] {
        [
            MusicPiece(
                id: chopinId,
                composer: "Chopin",
                title: "Nocturne Op.9 No.2",
                key: "E♭ major",
                lastPracticed: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
                isFocus: true,
                totalBars: 64,
                targetBPM: 132
            ),
            MusicPiece(
                id: bachId,
                composer: "Bach",
                title: "Invention No.8",
                key: "F major",
                lastPracticed: Calendar.current.date(byAdding: .day, value: -3, to: Date())!
            ),
            MusicPiece(
                id: debussyId,
                composer: "Debussy",
                title: "Clair de Lune",
                key: "D♭ major",
                lastPracticed: Calendar.current.date(byAdding: .day, value: -7, to: Date())!
            ),
            MusicPiece(
                id: beethovenId,
                composer: "Beethoven",
                title: "Sonata No.14 (1st mvt)",
                key: "C♯ minor",
                lastPracticed: Calendar.current.date(byAdding: .day, value: -14, to: Date())!
            ),
            MusicPiece(
                id: satieId,
                composer: "Satie",
                title: "Gymnopédie No.1",
                key: "D major",
                lastPracticed: Calendar.current.date(byAdding: .day, value: -21, to: Date())!
            ),
        ]
    }

    static var practiceLogEntries: [PracticeLogEntry] {
        [
            PracticeLogEntry(
                pieceId: chopinId,
                date: Date(),
                barsRange: "Bars 12–14",
                tempo: 68,
                outcome: "Clean"
            ),
            PracticeLogEntry(
                pieceId: chopinId,
                date: Date(),
                barsRange: "Bars 28–32",
                tempo: 60,
                outcome: "Mixed"
            ),
            PracticeLogEntry(
                pieceId: chopinId,
                date: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
                barsRange: "Bars 4–6",
                tempo: 72,
                outcome: "Clean"
            ),
        ]
    }

    static var chopinProgress: PieceProgress {
        PieceProgress(
            pieceId: chopinId,
            totalBars: 64,
            newBars: 18,
            learningBars: 22,
            stableBars: 16,
            masteredBars: 8
        )
    }

    static var savedSelections: [SavedSelection] {
        [
            SavedSelection(
                pieceId: chopinId,
                name: "Full Run-Through",
                barSelection: BarSelection(pageIndex: 0, x: 100, y: 100, width: 400, height: 600),
                lastUsed: Calendar.current.date(byAdding: .day, value: -2, to: Date())!
            ),
            SavedSelection(
                pieceId: chopinId,
                name: "Middle Section",
                barSelection: BarSelection(pageIndex: 0, x: 100, y: 300, width: 400, height: 200),
                lastUsed: Calendar.current.date(byAdding: .day, value: -7, to: Date())!
            ),
            SavedSelection(
                pieceId: chopinId,
                name: "Opening Phrase",
                barSelection: BarSelection(pageIndex: 0, x: 100, y: 100, width: 400, height: 80),
                lastUsed: Calendar.current.date(byAdding: .day, value: -21, to: Date())!
            ),
        ]
    }
}
