import Foundation

/// Represents a practice segment (a specific section to practice)
struct PracticeSegment: Identifiable {
    let id = UUID()
    let barsRange: String
    let tempo: Int
    let tag: String // "Due", "Weak", "New", etc.
    var barSelection: BarSelection?
}

/// Represents a piano practice session
struct PracticeSession: Identifiable {
    let id = UUID()
    let piece: MusicPiece
    let barsRange: String
    let tempo: Int
    let reason: String
    let estimatedDuration: String
    let segmentCount: Int
    var barSelection: BarSelection?
    var segments: [PracticeSegment] = []
}

/// Represents a music piece to practice
struct MusicPiece: Identifiable {
    let id = UUID()
    let composer: String
    let title: String
    let key: String
    let lastPracticed: Date
    var isFocus: Bool = false

    var fullTitle: String {
        "\(composer) — \(title)"
    }

    var lastPracticedText: String {
        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.day], from: lastPracticed, to: now)

        if let days = components.day {
            switch days {
            case 0: return "Today"
            case 1: return "Yesterday"
            case 2...6: return "\(days) days ago"
            case 7...13: return "Last week"
            case 14...20: return "2 weeks ago"
            case 21...27: return "3 weeks ago"
            default: return "A while ago"
            }
        }
        return "Recently"
    }

    var metadata: String {
        "\(key) · \(lastPracticedText)"
    }
}

// MARK: - Mock Data
extension PracticeSegment {
    static let chopinSegment1 = PracticeSegment(
        barsRange: "Bars 12–14",
        tempo: 72,
        tag: "Due",
        barSelection: .chopinBars12_14
    )

    static let chopinSegment2 = PracticeSegment(
        barsRange: "Bars 28–32",
        tempo: 60,
        tag: "Weak"
    )

    static let chopinSegment3 = PracticeSegment(
        barsRange: "Bars 45–48",
        tempo: 52,
        tag: "New"
    )
}

extension PracticeSession {
    static let mock = PracticeSession(
        piece: .chopinNocturne,
        barsRange: "Bars 12–14",
        tempo: 72,
        reason: "Continue from yesterday",
        estimatedDuration: "~20 minutes",
        segmentCount: 3,
        barSelection: .chopinBars12_14,
        segments: [.chopinSegment1, .chopinSegment2, .chopinSegment3]
    )

    static let mockSessions: [PracticeSession] = [
        .mock,
        PracticeSession(
            piece: MusicPiece(
                composer: "Bach",
                title: "Prelude in C Major",
                key: "C major",
                lastPracticed: Calendar.current.date(byAdding: .day, value: -5, to: Date())!
            ),
            barsRange: "Bars 1–8",
            tempo: 60,
            reason: "New piece introduction",
            estimatedDuration: "~15 minutes",
            segmentCount: 2,
            segments: []
        ),
        PracticeSession(
            piece: .debussyClairDeLune,
            barsRange: "Bars 27–35",
            tempo: 48,
            reason: "Challenging section",
            estimatedDuration: "~25 minutes",
            segmentCount: 4,
            segments: []
        )
    ]
}

extension MusicPiece {
    static let chopinNocturne = MusicPiece(
        composer: "Chopin",
        title: "Nocturne Op.9 No.2",
        key: "E♭ major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
        isFocus: true
    )

    static let bachInvention = MusicPiece(
        composer: "Bach",
        title: "Invention No.8",
        key: "F major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -3, to: Date())!
    )

    static let debussyClairDeLune = MusicPiece(
        composer: "Debussy",
        title: "Clair de Lune",
        key: "D♭ major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    )

    static let beethovenSonata = MusicPiece(
        composer: "Beethoven",
        title: "Sonata No.14 (1st mvt)",
        key: "C♯ minor",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -14, to: Date())!
    )

    static let satieGymnopedie = MusicPiece(
        composer: "Satie",
        title: "Gymnopédie No.1",
        key: "D major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -21, to: Date())!
    )

    static let libraryPieces: [MusicPiece] = [
        .chopinNocturne,
        .bachInvention,
        .debussyClairDeLune,
        .beethovenSonata,
        .satieGymnopedie
    ]
}
