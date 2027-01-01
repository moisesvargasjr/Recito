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
        XCTAssertTrue(app.buttons.matching(identifier: AXID.Heard.moment).count == 2)
        // On an iPhone SE the verses can start below the fold, where they aren't built yet.
        let savedVerse = app.buttons[AXID.Heard.verse("43.3.16#1")]
        if !savedVerse.waitForExistence(timeout: 5) { app.swipeUp() }
        XCTAssertTrue(savedVerse.waitForExistence(timeout: 5), "the verse is saved with the talk")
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

    /// Chapter around the verse, fixing it, the live transcript, and details.
    func testFixTranscriptAndDetails() throws {
        guard let path = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"] else {
            throw XCTSkip("RECITO_BIBLE_EPUB is not set")
        }
        // Enough to fill the transcript, so there is something to scroll back to.
        startApp(bible: path, moreWords: String(repeating: " y el orador sigue hablando un rato más", count: 9))
        openListening()
        app.buttons[AXID.Listening.toggle].tap()
        XCTAssertTrue(app.buttons[AXID.Listening.verse("46.13.4#1")].waitForExistence(timeout: 30))
        let john = app.buttons[AXID.Listening.verse("43.3.16#1")]
        john.tap()
        let cited = app.element(AXID.Bible.text)
        XCTAssertTrue(cited.waitForExistence(timeout: 5))
        assertHittable(cited, "the cited verse is scrolled into view")
        screenshot("listening-chapter")

        app.buttons[AXID.Bible.fix].tap()
        let suggestion = app.buttons[AXID.PassagePicker.suggestion(62)]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
        screenshot("listening-fix")
        suggestion.tap()
        wait(for: suggestion, "exists == false")
        XCTAssertTrue(john.staticTexts["1 Juan 3:16"].exists || john.label.contains("1 Juan 3:16"), john.label)

        app.buttons["Transcript"].tap()
        XCTAssertTrue(app.element(AXID.Listening.transcript).waitForExistence(timeout: 5))
        screenshot("listening-transcript")
        rotate(to: .landscapeLeft)
        settle()
        screenshot("listening-transcript-landscape")
        assertHittable(app.buttons[AXID.Listening.mark], "Mark button beside the transcript")
        assertHittable(cited, "still at the verse after turning")
        rotate(to: .portrait)
        settle()
        assertHittable(cited, "still at the verse after turning back")

        // Reading on is up to the person, even right after a turn.
        cited.swipeUp()
        app.element(AXID.Bible.verse).swipeUp()
        settle()
        XCTAssertFalse(cited.isHittable, "scrolling away sticks")
        screenshot("listening-transcript-long")
        app.element(AXID.Listening.transcript).swipeDown()
        let latest = app.buttons[AXID.Listening.jumpToLive]
        XCTAssertTrue(latest.waitForExistence(timeout: 5))
        latest.tap()
        wait(for: latest, "exists == false")

        app.buttons[AXID.Listening.details].tap()
        let speaker = app.textFields[AXID.Heard.detailsSpeaker]
        XCTAssertTrue(speaker.waitForExistence(timeout: 5))
        speaker.tap()
        speaker.typeText("Orador Ejemplo")
        screenshot("listening-details")
        app.buttons[AXID.Heard.detailsSave].tap()
        wait(for: speaker, "exists == false")
        let finish = app.buttons[AXID.Listening.finish]
        let returned = finish.waitForExistence(timeout: 10)
        screenshot("listening-after-details")
        XCTAssertTrue(returned, "the toolbar is back after the sheet")
        finish.tap()
        XCTAssertTrue(app.staticTexts["Orador Ejemplo"].waitForExistence(timeout: 10))
        let saved = app.buttons[AXID.Heard.verse("43.3.16#1")]
        XCTAssertTrue(saved.label.contains("1 Juan 3:16"), saved.label)
        // Pick by hand from a saved talk.
        saved.tap()
        app.buttons[AXID.Bible.fix].tap()
        app.buttons["Another verse in 1 Juan 3"].tap()
        app.buttons[AXID.PassagePicker.verse(18)].tap()
        XCTAssertTrue(app.staticTexts["1 Juan 3:18"].firstMatch.waitForExistence(timeout: 5))
        screenshot("listening-saved-fixed")

        app.buttons[AXID.Bible.fix].tap()
        app.buttons[AXID.PassagePicker.remove].tap()
        wait(for: saved, "exists == false")
        XCTAssertTrue(app.buttons[AXID.Heard.verse("46.13.4#1")].isHittable, "both sheets closed, the other verse is kept")
    }

    private func startApp(bible: String?, reset: Bool = true, moreWords: String = "") {
        let application = XCUIApplication()
        application.launchArguments = ["-uitest", "-noAnimations", "-seed", "samples"] + (reset ? ["-reset"] : [])
        application.launchEnvironment["RECITO_BIBLE_EPUB"] = bible
        application.launchEnvironment["RECITO_FAKE_SPEECH_WORDS"] = """
        Hermanos leamos Juan capítulo 3 versículo 16 donde vemos cuánto nos ama Dios \
        y ahora vamos a primera de Corintios 13 4 al 7 para ver qué es el amor
        """ + moreWords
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
