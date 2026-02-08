import Foundation

/// Represents a practice segment (a specific section to practice)
struct PracticeSegment: Identifiable, Codable, Sendable {
    let id: UUID
    let barsRange: String
    let tempo: Int
    let tag: String // "Due", "Weak", "New", etc.
    var barSelection: BarSelection?

    init(id: UUID = UUID(), barsRange: String, tempo: Int, tag: String, barSelection: BarSelection? = nil) {
        self.id = id
        self.barsRange = barsRange
        self.tempo = tempo
        self.tag = tag
        self.barSelection = barSelection
    }
}

/// Represents a piano practice session
struct PracticeSession: Identifiable, Codable, Sendable {
    let id: UUID
    let piece: MusicPiece
    let barsRange: String
    let tempo: Int
    let reason: String
    let estimatedDuration: String
    let segmentCount: Int
    var barSelection: BarSelection?
    var segments: [PracticeSegment]

    init(id: UUID = UUID(), piece: MusicPiece, barsRange: String, tempo: Int, reason: String, estimatedDuration: String, segmentCount: Int, barSelection: BarSelection? = nil, segments: [PracticeSegment] = []) {
        self.id = id
        self.piece = piece
        self.barsRange = barsRange
        self.tempo = tempo
        self.reason = reason
        self.estimatedDuration = estimatedDuration
        self.segmentCount = segmentCount
        self.barSelection = barSelection
        self.segments = segments
    }
}

/// Represents a music piece to practice
struct MusicPiece: Identifiable, Codable, Sendable {
    let id: UUID
    let composer: String
    let title: String
    let key: String
    var lastPracticed: Date
    var isFocus: Bool
    var totalBars: Int?
    var targetBPM: Int?
    var pdfFileName: String?

    init(id: UUID = UUID(), composer: String, title: String, key: String, lastPracticed: Date, isFocus: Bool = false, totalBars: Int? = nil, targetBPM: Int? = nil, pdfFileName: String? = nil) {
        self.id = id
        self.composer = composer
        self.title = title
        self.key = key
        self.lastPracticed = lastPracticed
        self.isFocus = isFocus
        self.totalBars = totalBars
        self.targetBPM = targetBPM
        self.pdfFileName = pdfFileName
    }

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
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
        composer: "Chopin",
        title: "Nocturne Op.9 No.2",
        key: "E♭ major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
        isFocus: true,
        totalBars: 64,
        targetBPM: 132
    )

    static let bachInvention = MusicPiece(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
        composer: "Bach",
        title: "Invention No.8",
        key: "F major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -3, to: Date())!
    )

    static let debussyClairDeLune = MusicPiece(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
        composer: "Debussy",
        title: "Clair de Lune",
        key: "D♭ major",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    )

    static let beethovenSonata = MusicPiece(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
        composer: "Beethoven",
        title: "Sonata No.14 (1st mvt)",
        key: "C♯ minor",
        lastPracticed: Calendar.current.date(byAdding: .day, value: -14, to: Date())!
    )

    static let satieGymnopedie = MusicPiece(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!,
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
