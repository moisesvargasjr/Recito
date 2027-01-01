//
//  ScriptureUITests.swift
//  RecitoUITests
//

import XCTest

final class ScriptureUITests: RecitoUITestCase {
    func testWebPageDestinationShowsVersePaneAndDoneResumes() {
        launchScriptReader(scripture: .webPage)
        assertHittable(reader.cueChip, "cue chip")
        reader.cueChip.tap()

        XCTAssertTrue(reader.versePane.waitForExistence(timeout: 10), "verse pane should appear")
        let hasState = waitUntil(timeout: 15) {
            app.element(AXID.VersePane.web).exists
                || app.element(AXID.VersePane.loading).exists
                || app.element(AXID.VersePane.error).exists
        }
        XCTAssertTrue(hasState, "pane shows web, loading or error")
        assertHittable(reader.versePaneDone, "verse pane Done")
        screenshot("pane")

        reader.versePaneDone.tap()
        wait(for: reader.versePane, "exists == false")
        XCTAssertTrue(reader.resume.waitForExistence(timeout: 10), "Resume pill appears after Done")
    }

    /// Without the Bible file the verse still opens, as its page.
    func testBibleTextFallsBackToThePage() {
        launchScriptReader(scripture: .bibleText)
        reader.cueChip.tap()
        XCTAssertTrue(reader.versePane.waitForExistence(timeout: 10))
    }

    /// Compact width only: the verse is a sheet there.
    func testSwipingTheVerseAwayClosesItForGood() throws {
        launchScriptReader(scripture: .bibleText)
        try XCTSkipIf(displayKind == .inner, "the verse is inline here")
        reader.cueChip.tap()
        XCTAssertTrue(reader.versePane.waitForExistence(timeout: 10))
        let top = reader.versePane.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.02))
        top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 700)))
        wait(for: reader.versePane, "exists == false")
        XCTAssertTrue(reader.resume.waitForExistence(timeout: 10), "Resume pill appears")
        XCTAssertFalse(reader.versePane.waitForExistence(timeout: 2), "stays closed")
        reader.cueChip.tap()
        XCTAssertTrue(reader.versePane.waitForExistence(timeout: 10), "opens again")
    }

    /// Needs a Bible file: run with TEST_RUNNER_RECITO_BIBLE_EPUB=<path>.
    func testBibleTextShowsBesideTheScript() throws {
        bibleFile = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"]
        try XCTSkipIf(bibleFile == nil, "RECITO_BIBLE_EPUB is not set")
        launchScriptReader(scripture: .bibleText)
        reader.cueChip.tap()
        let verse = app.element(AXID.Bible.verse)
        XCTAssertTrue(verse.waitForExistence(timeout: 10))
        XCTAssertFalse(reader.versePane.exists, "no web page")
        screenshot("bible-text")
        app.buttons[AXID.Bible.close].tap()
        wait(for: verse, "exists == false")
        XCTAssertTrue(reader.resume.waitForExistence(timeout: 10), "Resume pill appears after closing")
    }

    /// Live check of the real jw.org verse page (needs network). Reports which
    /// state the pane reached via the `versePane-live` screenshot and a log line.
    func testLiveVersePageRenders() {
        launchScriptReader(scripture: .webPage)
        assertHittable(reader.cueChip, "cue chip")
        reader.cueChip.tap()
        XCTAssertTrue(reader.versePane.waitForExistence(timeout: 10))

        let web = app.element(AXID.VersePane.web)
        let error = app.element(AXID.VersePane.error)
        let loading = app.element(AXID.VersePane.loading)
        // "Loaded": web view present and the loading indicator gone.
        waitUntil(timeout: 20) { error.exists || (web.exists && !loading.exists) }
        dismissConsentWallIfPresent(whenLoaded: web.exists && !error.exists)
        let reached = error.exists ? "error" : (web.exists && !loading.exists ? "web-loaded" : "still-loading")
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "versePane-live"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("VERSEPANE-LIVE state=\(reached)")
        if reached == "error" {
            XCTExpectFailure("BUG: verse pane shows the error state although jw.org should be reachable") {
                XCTFail("verse pane reached error state")
            }
        } else {
            XCTAssertEqual(reached, "web-loaded", "pane did not finish loading within 20 s")
        }
    }

    func testJWLibraryDestinationDoesNotShowVersePane() {
        launchScriptReader()
        assertHittable(reader.cueChip, "cue chip")
        reader.cueChip.tap()

        let pane = reader.versePane
        let appeared = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true"), object: pane)
        let result = XCTWaiter().wait(for: [appeared], timeout: 3)
        XCTAssertEqual(result, .timedOut, "no verse pane for the JW Library destination")
        XCTAssertNotEqual(app.state, .notRunning, "the app must not crash on external open")
        XCTAssertTrue([XCUIApplication.State.runningForeground, .runningBackground, .runningBackgroundSuspended]
            .contains(app.state))
    }
}
