//
//  ListeningUITests.swift
//  RecitoUITests
//

import XCTest

final class ListeningUITests: RecitoUITestCase {
    func testVersesAppearWhileListening() {
        startApp(bible: nil)
        openListening()
        let toggle = app.buttons[AXID.Listening.toggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        screenshot("listening-ready")
        toggle.tap()

        XCTAssertTrue(app.buttons[AXID.Listening.verse("43.3.16#1")].waitForExistence(timeout: 15), "Juan 3:16")
        XCTAssertTrue(app.buttons[AXID.Listening.verse("46.13.4#1")].waitForExistence(timeout: 20), "1 Corintios 13:4-7")
        XCTAssertTrue(app.element(AXID.VersePane.root).exists, "the newest verse opens by itself")
        let mark = app.buttons[AXID.Listening.mark]
        assertHittable(mark, "Mark button")
        waitForVerse()
        dismissConsentWallIfPresent(whenLoaded: app.element(AXID.VersePane.web).exists)
        settle()
        screenshot("listening-verses")
        app.buttons[AXID.Listening.verse("43.3.16#1")].tap()
        waitForVerse()
        settle()
        screenshot("listening-earlier-verse")
        mark.tap()
        XCTAssertTrue(app.buttons[AXID.Listening.moment].firstMatch.waitForExistence(timeout: 5), "marked")
        rotate(to: .landscapeLeft)
        settle()
        assertHittable(mark, "Mark button in landscape")
        screenshot("listening-landscape")
        rotate(to: .portrait)
        settle()

        app.buttons[AXID.Listening.note].tap()
        let field = app.element(AXID.Heard.noteField)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Para mi asignacion")
        app.buttons[AXID.Heard.noteSave].tap()

        // Finishing saves and opens the talk's notes.
        let finish = app.buttons[AXID.Listening.finish]
        wait(for: field, "exists == false")
        finish.tap()
        XCTAssertTrue(app.staticTexts[AXID.Heard.title].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons[AXID.Heard.verse("43.3.16#1")].exists)
        XCTAssertTrue(app.buttons.matching(identifier: AXID.Heard.moment).count == 2)
        settle()
        screenshot("listening-saved")

        // Still there after quitting the app.
        app.terminate()
        startApp(bible: nil, reset: false)
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'library.heard.'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "heard talk is on the home screen")
        settle()
        screenshot("listening-home")
        rotate(to: .landscapeLeft)
        settle()
        screenshot("listening-home-landscape")
        rotate(to: .portrait)
        row.tap()
        XCTAssertTrue(app.staticTexts[AXID.Heard.title].waitForExistence(timeout: 10))
    }

    func testSetupHintExplainsTheDownload() {
        startApp(bible: nil)
        openListening()
        let hint = app.buttons[AXID.Bible.setupHint]
        assertHittable(hint, "setup hint")
        hint.tap()
        XCTAssertTrue(app.buttons[AXID.Bible.download].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[AXID.Bible.choose].exists)
        screenshot("listening-setup")
    }

    /// Needs the real file: run with TEST_RUNNER_RECITO_BIBLE_EPUB=<path to nwt_S.epub>.
    func testVersesShowAsPlainText() throws {
        guard let path = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"] else {
            throw XCTSkip("RECITO_BIBLE_EPUB is not set")
        }
        startApp(bible: path)
        openListening()
        XCTAssertFalse(app.buttons[AXID.Bible.setupHint].exists, "no hint once the Bible is there")
        let toggle = app.buttons[AXID.Listening.toggle]
        toggle.tap()
        XCTAssertTrue(app.buttons[AXID.Listening.verse("46.13.4#1")].waitForExistence(timeout: 30))
        settle()
        XCTAssertTrue(app.element(AXID.Bible.verse).exists)
        XCTAssertFalse(app.element(AXID.VersePane.root).exists, "no web page")
        screenshot("listening-text-range")
        app.buttons[AXID.Listening.verse("43.3.16#1")].tap()
        settle()
        screenshot("listening-text-verse")
        rotate(to: .landscapeLeft)
        settle()
        screenshot("listening-text-landscape")
    }

    private func startApp(bible: String?, reset: Bool = true) {
        let application = XCUIApplication()
        application.launchArguments = ["-uitest", "-noAnimations", "-seed", "samples"] + (reset ? ["-reset"] : [])
        application.launchEnvironment["RECITO_BIBLE_EPUB"] = bible
        application.launchEnvironment["RECITO_FAKE_SPEECH_WORDS"] = """
        Hermanos leamos Juan capítulo 3 versículo 16 donde vemos cuánto nos ama Dios \
        y ahora vamos a primera de Corintios 13 4 al 7 para ver qué es el amor
        """
        application.launch()
        app = application
    }

    private func openListening() {
        ControlLookup.find(in: app, id: AXID.Listening.open, label: "Listen").tap()
        XCTAssertTrue(app.buttons[AXID.Listening.toggle].waitForExistence(timeout: 10))
    }

    private func waitForVerse() {
        waitUntil(timeout: 20) { !app.element(AXID.VersePane.loading).exists }
    }

    /// Lets the page finish scrolling to its verse before a screenshot.
    private func settle() {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "settle")], timeout: 4)
    }
}
