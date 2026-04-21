import Testing
import Foundation
@testable import Piano_Practice_Accompany

struct PianoPracticeAccompanyTests {

    @Test func appStateStartsEmpty() {
        let state = AppState(skipLoad: true)
        #expect(state.pieces.isEmpty)
        #expect(state.segments.isEmpty)
        #expect(state.sessions.isEmpty)
        #expect(state.attempts.isEmpty)
    }

    @Test func tempoProgressionBumpsOnCleanAttempt() {
        let piece = Piece(name: "P", pdfFilename: "x.pdf", targetTempo: 120, createdAt: Date())
        let segment = Segment(
            pieceId: piece.id,
            bounds: [SegmentBounds(pageIndex: 0, rect: .init(x: 0, y: 0, width: 100, height: 50))],
            name: "Bars 1-4",
            targetTempo: 80,
            finalTargetTempo: 120,
            currentTempo: 80,
            createdAt: Date()
        )
        let attempt = Attempt(
            segmentId: segment.id,
            sessionId: UUID(),
            startedAt: Date(),
            mode: .rep,
            tempo: 80,
            repResults: [.clean, .clean, .clean, .clean, .clean],
            consecutiveCleanCount: 5
        )
        let updated = RecommendationEngine.applyTempoProgression(segment: segment, attempt: attempt, piece: piece)
        #expect(updated.currentTempo == 85)
    }

    @Test func tempoProgressionRegressesOnRoughAttempt() {
        let piece = Piece(name: "P", pdfFilename: "x.pdf", targetTempo: 120, createdAt: Date())
        let segment = Segment(
            pieceId: piece.id,
            bounds: [SegmentBounds(pageIndex: 0, rect: .init(x: 0, y: 0, width: 100, height: 50))],
            name: "Bars 1-4",
            targetTempo: 80,
            finalTargetTempo: 120,
            currentTempo: 80,
            createdAt: Date()
        )
        let attempt = Attempt(
            segmentId: segment.id,
            sessionId: UUID(),
            startedAt: Date(),
            mode: .rep,
            tempo: 80,
            repResults: [.rough, .rough, .rough, .rough, .rough],
            consecutiveCleanCount: 0
        )
        let updated = RecommendationEngine.applyTempoProgression(segment: segment, attempt: attempt, piece: piece)
        #expect(updated.currentTempo == 75)
    }

    @Test func sessionStartCreatesSingleModule() {
        let state = AppState(skipLoad: true)
        let piece = Piece(name: "P", pdfFilename: "x.pdf", createdAt: Date())
        state.addPiece(piece)
        let id = state.startSession(pieceId: piece.id, initialKind: .freePractice)
        #expect(state.currentSessionId == id)
        #expect(state.sessions.count == 1)
        #expect(state.sessionModules.count == 1)
        #expect(state.currentModule?.kind == .freePractice)
    }

    @Test func switchModuleEndsPreviousAndStartsNew() {
        let state = AppState(skipLoad: true)
        let piece = Piece(name: "P", pdfFilename: "x.pdf", createdAt: Date())
        state.addPiece(piece)
        state.startSession(pieceId: piece.id, initialKind: .guidedPractice)
        let firstModuleId = state.currentModuleId
        state.switchModule(to: .freePractice)
        #expect(state.sessionModules.count == 2)
        let first = state.sessionModules.first { $0.id == firstModuleId }
        #expect(first?.endedAt != nil)
        #expect(state.currentModule?.kind == .freePractice)
    }

    @Test func endSessionClosesModuleAndSession() {
        let state = AppState(skipLoad: true)
        let piece = Piece(name: "P", pdfFilename: "x.pdf", createdAt: Date())
        state.addPiece(piece)
        state.startSession(pieceId: piece.id, initialKind: .guidedPractice)
        let moduleId = state.currentModuleId!
        let sessionId = state.endSession(note: "done")
        #expect(sessionId != nil)
        #expect(state.currentSessionId == nil)
        let session = state.sessions.first!
        #expect(session.endedAt != nil)
        #expect(session.note == "done")
        let module = state.sessionModules.first { $0.id == moduleId }
        #expect(module?.endedAt != nil)
    }

    @Test func surfaceDerivationDashboardVsSession() {
        let state = AppState(skipLoad: true)
        let piece = Piece(name: "P", pdfFilename: "x.pdf", createdAt: Date())
        state.addPiece(piece)
        #expect(state.surface(for: piece.id) == .dashboard)

        state.startSession(pieceId: piece.id, initialKind: .freePractice)
        #expect(state.surface(for: piece.id) == .session)

        _ = state.endSession()
        #expect(state.surface(for: piece.id) == .dashboard)
    }

    @Test func segmentStatsMarksReadyToAdvance() {
        let state = AppState(skipLoad: true)
        let piece = Piece(name: "P", pdfFilename: "x.pdf", targetTempo: 120, createdAt: Date())
        state.addPiece(piece)
        let segment = Segment(
            pieceId: piece.id,
            bounds: [SegmentBounds(pageIndex: 0, rect: .init(x: 0, y: 0, width: 100, height: 50))],
            name: "Bars 1-4",
            targetTempo: 80,
            finalTargetTempo: 120,
            currentTempo: 80,
            createdAt: Date()
        )
        state.addSegment(segment)
        state.startSession(pieceId: piece.id, initialKind: .guidedPractice)
        // Log 3 clean attempts at 80 BPM
        for _ in 0..<3 {
            let attempt = Attempt(
                segmentId: segment.id,
                sessionId: state.currentSessionId!,
                startedAt: Date(),
                mode: .rep,
                tempo: 80,
                repResults: [.clean, .clean, .clean, .clean, .clean],
                consecutiveCleanCount: 5
            )
            state.addAttempt(attempt)
        }
        let summary = SegmentStats.summary(for: state.segment(for: segment.id)!,
                                            piece: piece,
                                            allAttempts: state.attempts)
        #expect(summary.rationale.contains("Ready to advance"))
    }

    @MainActor
    @Test func deleteAudioMarksRecordWithoutWipingPracticeData() {
        let state = AppState(skipLoad: true)
        let piece = Piece(name: "P", pdfFilename: "x.pdf", createdAt: Date())
        state.addPiece(piece)
        state.startSession(pieceId: piece.id, initialKind: .freePractice)
        let sid = state.currentSessionId!
        state.applyAudioRecording(
            AudioRecording(startedAt: Date().addingTimeInterval(-60),
                           endedAt: Date(),
                           durationSeconds: 60,
                           endReason: .sessionEnded),
            to: sid
        )
        #expect(state.session(for: sid)?.audioRecording?.endReason == .sessionEnded)

        state.deleteAudio(for: sid)
        #expect(state.session(for: sid)?.audioRecording?.endReason == .userDeleted)
        #expect(state.session(for: sid)?.pieceId == piece.id)
        #expect(state.modules(for: sid).count == 1)
    }

    @Test func sessionDecodesV1PieceIdsField() throws {
        let pieceId = UUID()
        let sessionId = UUID()
        let started = Date()
        let iso = ISO8601DateFormatter()
        let json = """
        {
          "id": "\(sessionId.uuidString)",
          "pieceIds": ["\(pieceId.uuidString)"],
          "startedAt": "\(iso.string(from: started))",
          "attemptIds": []
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(Session.self, from: json)
        #expect(decoded.pieceId == pieceId)
        #expect(decoded.moduleIds.isEmpty)
    }

    @Test func metronomeStrongBeatsForCommonMeters() {
        // 4/4 with grouping [2, 2] — strong on 0 (beat 1) and 2 (beat 3).
        #expect(MetronomeService.isStrongBeat(index: 0, grouping: [2, 2]))
        #expect(!MetronomeService.isStrongBeat(index: 1, grouping: [2, 2]))
        #expect(MetronomeService.isStrongBeat(index: 2, grouping: [2, 2]))
        #expect(!MetronomeService.isStrongBeat(index: 3, grouping: [2, 2]))

        // 3/4 with grouping [3] — strong on 0 only.
        #expect(MetronomeService.isStrongBeat(index: 0, grouping: [3]))
        #expect(!MetronomeService.isStrongBeat(index: 1, grouping: [3]))
        #expect(!MetronomeService.isStrongBeat(index: 2, grouping: [3]))

        // 6/8 grouping [3, 3] — strong on 0 and 3 (beats 1 and 4).
        let sixEight = [3, 3]
        #expect(MetronomeService.isStrongBeat(index: 0, grouping: sixEight))
        #expect(!MetronomeService.isStrongBeat(index: 1, grouping: sixEight))
        #expect(!MetronomeService.isStrongBeat(index: 2, grouping: sixEight))
        #expect(MetronomeService.isStrongBeat(index: 3, grouping: sixEight))
        #expect(!MetronomeService.isStrongBeat(index: 4, grouping: sixEight))
        #expect(!MetronomeService.isStrongBeat(index: 5, grouping: sixEight))

        // 5/4 with [3, 2] — strong on 0 and 3 (beats 1 and 4).
        let fiveThreeTwo = [3, 2]
        #expect(MetronomeService.isStrongBeat(index: 0, grouping: fiveThreeTwo))
        #expect(!MetronomeService.isStrongBeat(index: 1, grouping: fiveThreeTwo))
        #expect(!MetronomeService.isStrongBeat(index: 2, grouping: fiveThreeTwo))
        #expect(MetronomeService.isStrongBeat(index: 3, grouping: fiveThreeTwo))
        #expect(!MetronomeService.isStrongBeat(index: 4, grouping: fiveThreeTwo))

        // 5/4 with [2, 3] — strong on 0 and 2 (beats 1 and 3).
        let fiveTwoThree = [2, 3]
        #expect(MetronomeService.isStrongBeat(index: 0, grouping: fiveTwoThree))
        #expect(!MetronomeService.isStrongBeat(index: 1, grouping: fiveTwoThree))
        #expect(MetronomeService.isStrongBeat(index: 2, grouping: fiveTwoThree))
        #expect(!MetronomeService.isStrongBeat(index: 3, grouping: fiveTwoThree))
        #expect(!MetronomeService.isStrongBeat(index: 4, grouping: fiveTwoThree))

        // 11/8 with [3, 3, 3, 2] — strong on 0, 3, 6, 9.
        let eleven = [3, 3, 3, 2]
        let strong: Set<Int> = [0, 3, 6, 9]
        for i in 0..<11 {
            #expect(MetronomeService.isStrongBeat(index: i, grouping: eleven) == strong.contains(i))
        }
    }

    @Test func pieceDefaultBeatGroupingMatchesSpec() {
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 2) == [2])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 3) == [3])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 4) == [2, 2])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 5) == [3, 2])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 6) == [3, 3])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 7) == [4, 3])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 9) == [3, 3, 3])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 11) == [3, 3, 3, 2])
        #expect(Piece.defaultBeatGrouping(forBeatsPerMeasure: 12) == [3, 3, 3, 3])
    }

    @Test func pieceResolvedBeatGroupingFallsBackWhenInvalid() {
        var piece = Piece(name: "P", pdfFilename: "x.pdf", createdAt: Date())
        piece.beatsPerMeasure = 4
        // No custom grouping — uses default.
        #expect(piece.resolvedBeatGrouping == [2, 2])

        // Custom grouping that doesn't sum to 4 — rejected, falls back.
        piece.beatGrouping = [3, 3]
        #expect(piece.resolvedBeatGrouping == [2, 2])

        // Valid custom grouping — respected.
        piece.beatsPerMeasure = 5
        piece.beatGrouping = [2, 3]
        #expect(piece.resolvedBeatGrouping == [2, 3])

        // Nil beatsPerMeasure — defaults to 4/4 with [2, 2].
        let fresh = Piece(name: "Q", pdfFilename: "y.pdf", createdAt: Date())
        #expect(fresh.resolvedBeatsPerMeasure == 4)
        #expect(fresh.resolvedBeatGrouping == [2, 2])
    }

    @Test func geometricSortOrdersByPageThenSystem() {
        let pieceId = UUID()
        let make: (Int, CGFloat, CGFloat) -> Segment = { page, x, y in
            Segment(
                pieceId: pieceId,
                bounds: [SegmentBounds(pageIndex: page, rect: CGRect(x: x, y: y, width: 100, height: 40))],
                name: "seg",
                targetTempo: 80,
                currentTempo: 80,
                createdAt: Date()
            )
        }
        // PDF coords: y increases upward. Top system sits at higher y.
        let p0_top_left = make(0, 10, 500)
        let p0_top_right = make(0, 200, 500)
        let p0_bot = make(0, 10, 100)
        let p1 = make(1, 10, 500)
        let shuffled = [p1, p0_bot, p0_top_right, p0_top_left]
        let sorted = GeometricSort.sort(shuffled, all: shuffled)
        #expect(sorted.map(\.id) == [p0_top_left.id, p0_top_right.id, p0_bot.id, p1.id])
    }
}
