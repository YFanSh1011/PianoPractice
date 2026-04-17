import XCTest

final class Piano_Practice_AccompanyUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchRendersLibrary() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.navigationBars["Piano Practice"].waitForExistence(timeout: 5))
    }
}
