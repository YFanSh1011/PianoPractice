import Testing
import Foundation
@testable import Piano_Practice_Accompany

private extension Data {
    mutating func appendLE(_ value: UInt16) {
        append(UInt8(value & 0xff))
        append(UInt8((value >> 8) & 0xff))
    }
    mutating func appendLE(_ value: UInt32) {
        append(UInt8(value & 0xff))
        append(UInt8((value >> 8) & 0xff))
        append(UInt8((value >> 16) & 0xff))
        append(UInt8((value >> 24) & 0xff))
    }
}

struct EditorStateTests {

    // MARK: - Demo state

    @Test func demoStateHasEightNotes() {
        let state = EditorState()
        // Reset to demo regardless of any loaded persistence
        state.seedDemoState()
        #expect(state.notes.count == 8)
        #expect(state.notes.filter(\.flagged).count == 2)
        #expect(state.notes.contains { $0.accidental == .sharp })
    }

    // MARK: - Selection

    @Test func tapSelectsAndDeselectsNote() {
        let state = EditorState()
        state.seedDemoState()
        let first = state.notes[0]
        state.toggleNote(first.id)
        #expect(state.selection.notes.contains(first.id))
        state.toggleNote(first.id)
        #expect(!state.selection.notes.contains(first.id))
    }

    @Test func clearSelectionClearsAllTypes() {
        let state = EditorState()
        state.seedDemoState()
        state.toggleNote(state.notes[0].id)
        state.toggleNote(state.notes[1].id)
        #expect(state.selection.totalCount == 2)
        state.clearSelection()
        #expect(state.selection.isEmpty)
    }

    // MARK: - Pitch

    @Test func pitchStepMovesSelectedNote() {
        let state = EditorState()
        state.seedDemoState()
        let note = state.notes[0]
        state.toggleNote(note.id)
        let originalY = note.y
        state.pitchStep(up: true)
        #expect(state.notes[0].y == originalY - LogicalSpace.ySnapStep)
    }

    @Test func pitchOctaveClampsAtBoundary() {
        let state = EditorState()
        state.seedDemoState()
        // move note all the way up by stacking octaves
        state.toggleNote(state.notes[0].id)
        state.pitchOctave(up: true)
        state.pitchOctave(up: true)
        state.pitchOctave(up: true)
        #expect(state.notes[0].y >= LogicalSpace.yMin)
        #expect(state.notes[0].y <= LogicalSpace.yMax)
    }

    @Test func draggingClearsFlag() {
        let state = EditorState()
        state.seedDemoState()
        let flaggedNote = state.notes.first(where: { $0.flagged })!
        state.dragNoteY(flaggedNote.id, toLogicalY: flaggedNote.y - 20)
        state.commitDrag(of: flaggedNote.id)
        let after = state.notes.first(where: { $0.id == flaggedNote.id })!
        #expect(after.flagged == false)
    }

    // MARK: - Duration & accidentals

    @Test func setDurationAppliesToAllSelected() {
        let state = EditorState()
        state.seedDemoState()
        let a = state.notes[0].id
        let b = state.notes[3].id
        state.toggleNote(a)
        state.toggleNote(b)
        state.setDuration(.sixteenth)
        #expect(state.notes.first(where: { $0.id == a })!.duration == .sixteenth)
        #expect(state.notes.first(where: { $0.id == b })!.duration == .sixteenth)
        #expect(state.allSelectedNotesHave(duration: .sixteenth))
    }

    @Test func toggleAccidentalAddsAndRemoves() {
        let state = EditorState()
        state.seedDemoState()
        let id = state.notes[0].id
        state.toggleNote(id)
        state.toggleAccidental(.sharp)
        #expect(state.notes.first(where: { $0.id == id })!.accidental == .sharp)
        state.toggleAccidental(.sharp)
        #expect(state.notes.first(where: { $0.id == id })!.accidental == nil)
    }

    // MARK: - Attachments

    @Test func toggleAttachmentAddsAndCascadesOnDelete() {
        let state = EditorState()
        state.seedDemoState()
        let id = state.notes[0].id
        state.toggleNote(id)
        state.toggleAttachment(.staccato)
        #expect(state.attachments.contains { $0.noteId == id && $0.kind == .staccato })

        // Delete the note → attachment should cascade away.
        state.deleteSelection()
        #expect(!state.notes.contains { $0.id == id })
        #expect(!state.attachments.contains { $0.noteId == id })
    }

    // MARK: - Ranges

    @Test func slurTogglesBetweenFirstAndLastSelected() {
        let state = EditorState()
        state.seedDemoState()
        state.toggleNote(state.notes[0].id)
        state.toggleNote(state.notes[3].id)
        state.toggleRange(kind: .slur)
        #expect(state.rangeMatchingSelection(kind: .slur) != nil)
        state.toggleRange(kind: .slur)
        #expect(state.rangeMatchingSelection(kind: .slur) == nil)
    }

    @Test func deletingNoteRemovesDependentRanges() {
        let state = EditorState()
        state.seedDemoState()
        state.toggleNote(state.notes[0].id)
        state.toggleNote(state.notes[3].id)
        state.toggleRange(kind: .slur)
        #expect(state.ranges.count == 1)

        // delete note 0 only
        state.clearSelection()
        state.toggleNote(state.notes[0].id)
        state.deleteSelection()
        #expect(state.ranges.isEmpty)
    }

    // MARK: - Dynamics / Tempo

    @Test func dynamicReplacesAndRemoves() {
        let state = EditorState()
        state.seedDemoState()
        let id = state.notes[0].id
        state.toggleNote(id)
        state.toggleDynamic(.mf)
        #expect(state.dynamic(on: id)?.marking == .mf)
        state.toggleDynamic(.ff)
        #expect(state.dynamic(on: id)?.marking == .ff)
        state.toggleDynamic(.ff)
        #expect(state.dynamic(on: id) == nil)
    }

    // MARK: - Placement

    @Test func placeNoteAppendsToCollection() {
        let state = EditorState()
        state.seedDemoState()
        let countBefore = state.notes.count
        state.placeNote(at: CGPoint(x: 300, y: 113), isGrace: false)
        #expect(state.notes.count == countBefore + 1)
        #expect(state.notes.last?.y == 110)  // snapped to 10
    }

    @Test func placeBarlineAppends() {
        let state = EditorState()
        state.seedDemoState()
        state.placeBarline(.repeatStart, at: 250)
        #expect(state.barlines.last?.type == .repeatStart)
    }

    // MARK: - Persistence round-trip

    @Test func snapshotRoundTripsThroughCodable() throws {
        let state = EditorState()
        state.seedDemoState()
        state.toggleNote(state.notes[0].id)
        state.toggleAccidental(.flat)
        let snapshot = state.makeSnapshot()

        let encoded = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(PersistedScore.self, from: encoded)

        #expect(decoded.notes.count == snapshot.notes.count)
        #expect(decoded.notes.first(where: { $0.accidental == .flat }) != nil)
    }

    // MARK: - Undo / Redo

    @Test func undoRevertsLastMutation() {
        let state = EditorState()
        state.seedDemoState()
        let id = state.notes[0].id
        state.toggleNote(id)

        #expect(state.canUndo == false)
        state.setDuration(.sixteenth)
        #expect(state.canUndo == true)
        #expect(state.notes[0].duration == .sixteenth)

        state.undo()
        #expect(state.notes[0].duration == .quarter)
        #expect(state.canRedo == true)
    }

    @Test func redoReapplies() {
        let state = EditorState()
        state.seedDemoState()
        state.toggleNote(state.notes[0].id)
        state.toggleAccidental(.flat)
        state.undo()
        #expect(state.notes[0].accidental == nil)
        state.redo()
        #expect(state.notes[0].accidental == .flat)
    }

    @Test func newMutationClearsRedoStack() {
        let state = EditorState()
        state.seedDemoState()
        state.toggleNote(state.notes[0].id)
        state.setDuration(.half)
        state.undo()
        #expect(state.canRedo == true)
        // undo clears selection; reselect to perform a new mutation
        state.toggleNote(state.notes[0].id)
        state.setDuration(.whole)
        #expect(state.canRedo == false)
    }

    @Test func dragBeginAndCommitCreatesOneHistoryStep() {
        let state = EditorState()
        state.seedDemoState()
        let noteId = state.notes[0].id
        #expect(state.canUndo == false)

        state.beginDrag(of: noteId)
        state.dragNoteY(noteId, toLogicalY: 120)
        state.dragNoteY(noteId, toLogicalY: 110)
        state.dragNoteY(noteId, toLogicalY: 100)
        state.commitDrag(of: noteId)

        #expect(state.canUndo == true)
        state.undo()
        #expect(state.notes[0].y == 150)   // original demo y
    }

    @Test func dragCancelLeavesNoHistoryEntry() {
        let state = EditorState()
        state.seedDemoState()
        let noteId = state.notes[0].id

        state.beginDrag(of: noteId)
        state.cancelDrag()
        #expect(state.canUndo == false)
    }

    // MARK: - MXL extraction

    @Test func mxlExtractorInflatesStoredEntry() throws {
        let xmlText = "<?xml version=\"1.0\"?><score-partwise><part-list/><part id=\"P1\"/></score-partwise>"
        let zip = Self.miniZip(entries: [
            ("META-INF/container.xml",
             #"<?xml version="1.0"?><container><rootfiles><rootfile full-path="sheet.xml"/></rootfiles></container>"#),
            ("sheet.xml", xmlText),
        ])
        let extracted = try MXLExtractor.extractMusicXML(from: zip)
        #expect(extracted == xmlText)
    }

    @Test func mxlExtractorFindsXMLWhenNoContainer() throws {
        let xmlText = "<?xml version=\"1.0\"?><score-partwise/>"
        let zip = Self.miniZip(entries: [
            ("score.xml", xmlText),
        ])
        let extracted = try MXLExtractor.extractMusicXML(from: zip)
        #expect(extracted == xmlText)
    }

    /// Build a minimal ZIP with stored-only (method 0) entries in memory.
    private static func miniZip(entries: [(name: String, text: String)]) -> Data {
        var blob = Data()
        var cdir = Data()
        var cdEntries: [(offset: UInt32, name: String, size: UInt32)] = []

        for (name, text) in entries {
            let nameBytes = Data(name.utf8)
            let payload = Data(text.utf8)
            let offset = UInt32(blob.count)

            var lfh = Data()
            lfh.appendLE(UInt32(0x04034b50))
            lfh.appendLE(UInt16(20))
            lfh.appendLE(UInt16(0))
            lfh.appendLE(UInt16(0))              // method 0 = stored
            lfh.appendLE(UInt16(0))
            lfh.appendLE(UInt16(0))
            lfh.appendLE(UInt32(0))              // crc (not validated)
            lfh.appendLE(UInt32(payload.count))
            lfh.appendLE(UInt32(payload.count))
            lfh.appendLE(UInt16(nameBytes.count))
            lfh.appendLE(UInt16(0))
            lfh.append(nameBytes)
            blob.append(lfh)
            blob.append(payload)

            cdEntries.append((offset, name, UInt32(payload.count)))
        }

        for (offset, name, size) in cdEntries {
            let nameBytes = Data(name.utf8)
            cdir.appendLE(UInt32(0x02014b50))
            cdir.appendLE(UInt16(20))
            cdir.appendLE(UInt16(20))
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt16(0))    // method 0
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt32(0))
            cdir.appendLE(UInt32(size))
            cdir.appendLE(UInt32(size))
            cdir.appendLE(UInt16(nameBytes.count))
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt16(0))
            cdir.appendLE(UInt32(0))
            cdir.appendLE(UInt32(offset))
            cdir.append(nameBytes)
        }

        let cdSize = UInt32(cdir.count)
        let cdOffset = UInt32(blob.count)
        blob.append(cdir)

        blob.appendLE(UInt32(0x06054b50))
        blob.appendLE(UInt16(0))
        blob.appendLE(UInt16(0))
        blob.appendLE(UInt16(cdEntries.count))
        blob.appendLE(UInt16(cdEntries.count))
        blob.appendLE(cdSize)
        blob.appendLE(cdOffset)
        blob.appendLE(UInt16(0))
        return blob
    }

    // MARK: - MusicXML parts

    @Test func partsListEnumeratesAllScoreParts() {
        let xml = """
        <score-partwise>
          <part-list>
            <score-part id="P1"><part-name>Voice</part-name></score-part>
            <score-part id="P2"><part-name>Piano</part-name></score-part>
          </part-list>
          <part id="P1"><measure number="1"></measure></part>
          <part id="P2"><measure number="1"><attributes><staves>2</staves></attributes></measure></part>
        </score-partwise>
        """
        let parts = MusicXMLParts.list(in: xml)
        #expect(parts.count == 2)
        #expect(parts[0].id == "P1")
        #expect(parts[0].name == "Voice")
        #expect(parts[0].staffCount == 1)
        #expect(parts[1].id == "P2")
        #expect(parts[1].name == "Piano")
        #expect(parts[1].staffCount == 2)
    }

    @Test func partsFilterDropsUnselectedParts() {
        let xml = """
        <score-partwise>
          <part-list>
            <score-part id="P1"><part-name>Voice</part-name></score-part>
            <score-part id="P2"><part-name>Piano</part-name></score-part>
          </part-list>
          <part id="P1"><measure number="1"><note><rest/><duration>4</duration></note></measure></part>
          <part id="P2"><measure number="1"><note><rest/><duration>4</duration></note></measure></part>
        </score-partwise>
        """
        let out = MusicXMLParts.filter(xml, keep: ["P2"])
        #expect(!out.contains("id=\"P1\""))
        #expect(out.contains("id=\"P2\""))
        #expect(out.contains("Piano"))
    }

    // MARK: - Snap

    @Test func snapClampsBeyondRange() {
        #expect((500.0).snappedToStaffY() == LogicalSpace.yMax)
        #expect((-100.0).snappedToStaffY() == LogicalSpace.yMin)
        #expect((117.0).snappedToStaffY() == 120)
    }
}
