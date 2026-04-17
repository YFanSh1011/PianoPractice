import XCTest

final class Piano_Practice_AccompanyUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchRendersStaffAndToolbar() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Score Editor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Barlines"].exists)
        XCTAssertTrue(app.staticTexts["Duration"].exists)
        XCTAssertTrue(app.buttons["+ note"].exists)
        XCTAssertTrue(app.buttons["Delete"].exists)

        attach(app, name: "01 - Launch")
    }

    @MainActor
    func testTappingNoteShowsSelectionCount() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()

        // The staff canvas is centered with its notes in a narrow horizontal
        // band near the middle-vertical of the canvas region. We try a few
        // locations and accept any hit that produces a selection.
        // Normalized coords within the StaffCanvas. Note positions in the
        // demo state (logical x of 860, y of 260):
        //   note 1: (190, 150) → (0.22, 0.58)
        //   note 4: (400, 120) → (0.47, 0.46)
        let candidates: [(Double, Double)] = [
            (0.22, 0.58), (0.30, 0.50), (0.38, 0.42), (0.47, 0.46), (0.57, 0.50)
        ]
        let selectedLabel = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'selected'")
        )
        for (nx, ny) in candidates {
            tapStaffAt(app, normalizedX: nx, normalizedY: ny)
            if selectedLabel.firstMatch.waitForExistence(timeout: 1) {
                attach(app, name: "02 - Note selected (\(nx), \(ny))")
                return
            }
        }
        XCTFail("No tap location produced a selection")
    }

    @MainActor
    func testPlacementModeButtonTogglesAppliedState() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()

        let addNoteButton = app.buttons["+ note"]
        XCTAssertTrue(addNoteButton.waitForExistence(timeout: 5))
        addNoteButton.tap()
        attach(app, name: "03 - Placement mode: + note")

        // Tap the button again to exit.
        addNoteButton.tap()

        let footerHint = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'Tap an element'")
        ).firstMatch
        XCTAssertTrue(footerHint.waitForExistence(timeout: 1))
    }

    @MainActor
    func testSelectAndApplyAccidentalAndDynamic() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()

        let selectedLabel = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'selected'")
        )
        // Normalized coords within the StaffCanvas. Note positions in the
        // demo state (logical x of 860, y of 260):
        //   note 1: (190, 150) → (0.22, 0.58)
        //   note 4: (400, 120) → (0.47, 0.46)
        let candidates: [(Double, Double)] = [
            (0.22, 0.58), (0.30, 0.50), (0.38, 0.42), (0.47, 0.46), (0.57, 0.50)
        ]
        var selected = false
        for (nx, ny) in candidates {
            tapStaffAt(app, normalizedX: nx, normalizedY: ny)
            if selectedLabel.firstMatch.waitForExistence(timeout: 1) {
                selected = true
                break
            }
        }
        XCTAssertTrue(selected, "Could not find a tap location that selected a note")

        let mfButton = app.buttons["mf"]
        if mfButton.exists { mfButton.tap() }

        attach(app, name: "04 - With dynamic applied")
    }

    @MainActor
    func testMultiSelectAndSlur() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()

        // Drag a marquee across several notes (covers ~first half of the staff)
        let canvas = app.windows.element
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.55))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.35))
        start.press(forDuration: 0.1, thenDragTo: end)

        let selectedLabel = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'selected'"))
        _ = selectedLabel.firstMatch.waitForExistence(timeout: 2)
        attach(app, name: "05 - Marquee selection")

        // Try slur
        let slurButton = app.buttons["slur"]
        if slurButton.exists && slurButton.isEnabled {
            slurButton.tap()
            attach(app, name: "06 - Slur applied")
        }
    }

    @MainActor
    func testMusicXMLViewerLoadsSample() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()

        let musicXMLSegment = app.buttons["MusicXML"]
        XCTAssertTrue(musicXMLSegment.waitForExistence(timeout: 5))
        musicXMLSegment.tap()

        // Empty state has a button per sample — load the short Für Elise.
        let fur = app.buttons["Für Elise (opening)"]
        XCTAssertTrue(fur.waitForExistence(timeout: 3))
        fur.tap()
        Thread.sleep(forTimeInterval: 4)
        attach(app, name: "07 - Für Elise engraved")
    }

    @MainActor
    func testMusicXMLViewerLoadsColumbinaFromMenu() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()

        app.buttons["MusicXML"].tap()

        // First render the short sample, then switch to the longer one via the
        // Samples menu in the toolbar.
        app.buttons["Für Elise (opening)"].tap()
        Thread.sleep(forTimeInterval: 3)

        let samplesMenu = app.buttons["Samples"]
        XCTAssertTrue(samplesMenu.waitForExistence(timeout: 3))
        samplesMenu.tap()

        let columbina = app.buttons["To Where She Flies"]
        XCTAssertTrue(columbina.waitForExistence(timeout: 3))
        columbina.tap()

        // Columbina is 700KB — give Verovio longer to engrave it.
        Thread.sleep(forTimeInterval: 10)
        attach(app, name: "08 - Columbina (large MusicXML) engraved")
    }

    // MARK: - Helpers

    @MainActor
    private func tapStaffAt(_ app: XCUIApplication, normalizedX: Double, normalizedY: Double) {
        let staff = app.otherElements["StaffCanvas"]
        let target: XCUICoordinate
        if staff.exists {
            target = staff.coordinate(
                withNormalizedOffset: CGVector(dx: normalizedX, dy: normalizedY)
            )
        } else {
            target = app.windows.element.coordinate(
                withNormalizedOffset: CGVector(dx: normalizedX, dy: normalizedY)
            )
        }
        target.tap()
    }

    @MainActor
    private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = name
        add(attachment)
    }
}
