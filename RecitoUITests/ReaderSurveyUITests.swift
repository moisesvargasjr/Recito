//
//  ReaderSurveyUITests.swift
//  RecitoUITests
//
//  Screenshots of the reader in each state and position, for looking over.
//

import XCTest

final class ReaderSurveyUITests: RecitoUITestCase {
    private struct Hold {
        let name: String
        let degrees: CGFloat?
        let orientation: UIDeviceOrientation
    }

    private var holds: [Hold] {
        if #available(iOS 27.3, *), XCUIDevice.shared.hinge != nil {
            return [
                Hold(name: "closed", degrees: 0, orientation: .portrait),
                Hold(name: "closed-turned", degrees: 0, orientation: .landscapeLeft),
                Hold(name: "flat", degrees: 180, orientation: .portrait),
                Hold(name: "flat-turned", degrees: 180, orientation: .landscapeLeft),
                Hold(name: "half", degrees: 110, orientation: .portrait),
                Hold(name: "half-turned", degrees: 110, orientation: .landscapeLeft),
            ]
        }
        return [
            Hold(name: "upright", degrees: nil, orientation: .portrait),
            Hold(name: "turned", degrees: nil, orientation: .landscapeLeft),
        ]
    }

    override func tearDownWithError() throws {
        if #available(iOS 27.3, *) { XCUIDevice.shared.hinge?.angle = 0 }
        try super.tearDownWithError()
    }

    func testScript() {
        bibleFile = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"]
        launchScriptReader(scripture: .bibleText)
        for _ in 0..<4 { reader.next.tap() }
        let place = reader.index
        survey("script")
        XCTAssertEqual(reader.index, place, "still at the same paragraph after every position")
        reader.cueChip.tap()
        XCTAssertTrue(app.element(AXID.Bible.verse).waitForExistence(timeout: 10) || reader.versePane.exists)
        survey("verse")
        if app.buttons[AXID.Bible.close].exists { app.buttons[AXID.Bible.close].tap() } else { reader.versePaneDone.tap() }
        XCTAssertTrue(reader.resume.waitForExistence(timeout: 10))
        survey("resume")
    }

    /// The chip and Resume share a row with the play controls when it's wide.
    func testBottomRowIsTappable() {
        launchScriptReader(scripture: .webPage)
        XCUIDevice.shared.orientation = .landscapeLeft
        waitForStableFrame()
        assertNoOverlap([("Cue chip", reader.cueChip), ("Prev", reader.prev), ("Next", reader.next)])
        press(reader.cueChip)
        XCTAssertTrue(reader.versePane.waitForExistence(timeout: 10))
        reader.versePaneDone.tap()
        XCTAssertTrue(reader.resume.waitForExistence(timeout: 10))
        assertNoOverlap([("Resume", reader.resume), ("Cue chip", reader.cueChip), ("Prev", reader.prev), ("Next", reader.next)])
        press(reader.resume)
        wait(for: reader.resume, "exists == false")
    }

    /// A touch at the element's center. XCUITest's own `tap()` picks a point
    /// outside controls that sit beside the floating bar on a sideways iPhone.
    private func press(_ element: XCUIElement) {
        let frame = element.frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
    }

    func testOutline() {
        launchOutlineReader()
        for _ in 0..<3 { reader.next.tap() }
        survey("outline")
    }

    func testBarsHidden() {
        launchScriptReader(extra: ["-chromeHideDelay", "1"])
        for _ in 0..<4 { reader.next.tap() }
        reader.play.tap()
        waitUntil(timeout: 3) { false }
        survey("playing")
    }

    private func survey(_ state: String) {
        for hold in holds {
            if #available(iOS 27.3, *), let degrees = hold.degrees { XCUIDevice.shared.hinge?.angle = degrees * .pi / 180 }
            XCUIDevice.shared.orientation = hold.orientation
            waitForStableFrame()
            waitUntil(timeout: 1.2) { false }
            screenshot("survey-\(state)-\(hold.name)")
        }
        XCUIDevice.shared.orientation = .portrait
        if #available(iOS 27.3, *) { XCUIDevice.shared.hinge?.angle = 0 }
        waitForStableFrame()
    }
}
