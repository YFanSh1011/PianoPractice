import Foundation

/// Represents a piano practice session
struct PracticeSession: Identifiable {
    let id = UUID()
    let piece: MusicPiece
    let barsRange: String
    let tempo: Int
    let reason: String
    let estimatedDuration: String
    let segmentCount: Int
}

/// Represents a music piece to practice
struct MusicPiece: Identifiable {
    let id = UUID()
    let composer: String
    let title: String

    var fullTitle: String {
        "\(composer) — \(title)"
    }
}

// MARK: - Mock Data
extension PracticeSession {
    static let mock = PracticeSession(
        piece: MusicPiece(
            composer: "Chopin",
            title: "Nocturne Op.9 No.2"
        ),
        barsRange: "Bars 12–14",
        tempo: 72,
        reason: "Continue from yesterday",
        estimatedDuration: "~20 minutes",
        segmentCount: 3
    )

    static let mockSessions: [PracticeSession] = [
        .mock,
        PracticeSession(
            piece: MusicPiece(
                composer: "Bach",
                title: "Prelude in C Major"
            ),
            barsRange: "Bars 1–8",
            tempo: 60,
            reason: "New piece introduction",
            estimatedDuration: "~15 minutes",
            segmentCount: 2
        ),
        PracticeSession(
            piece: MusicPiece(
                composer: "Debussy",
                title: "Clair de Lune"
            ),
            barsRange: "Bars 27–35",
            tempo: 48,
            reason: "Challenging section",
            estimatedDuration: "~25 minutes",
            segmentCount: 4
        )
    ]
}
