//
//  DuoPostureUITests.swift
//  RecitoUITests
//
//  Home, Listening mode and a saved talk in every way an iPhone Duo can be
//  held: closed, opened flat and half folded, both ways up. Moves the
//  simulator's hinge, so it is skipped on phones without one.
//

import XCTest

final class DuoPostureUITests: RecitoUITestCase {
    private struct Hold {
        let name: String
        let degrees: CGFloat
        let orientation: UIDeviceOrientation

        static let all = [
            Hold(name: "closed", degrees: 0, orientation: .portrait),
            Hold(name: "closed-turned", degrees: 0, orientation: .landscapeLeft),
            Hold(name: "flat", degrees: 180, orientation: .portrait),
            Hold(name: "flat-turned", degrees: 180, orientation: .landscapeLeft),
            Hold(name: "half", degrees: 110, orientation: .portrait),
            Hold(name: "half-turned", degrees: 110, orientation: .landscapeLeft),
            Hold(name: "half-turned-other", degrees: 110, orientation: .landscapeRight),
        ]
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        guard #available(iOS 27.3, *) else { throw XCTSkip("the simulator's hinge can't be moved before iOS 27.3") }
        try XCTSkipIf(XCUIDevice.shared.hinge == nil, "no hinge on this device")
        continueAfterFailure = true
    }

    override func tearDownWithError() throws {
        if #available(iOS 27.3, *) { XCUIDevice.shared.hinge?.angle = 0 }
        try super.tearDownWithError()
    }

    func testHome() {
        launch(seed: .many)
        library.waitForLoad()
        sweep("home") {
            check([("Listen", library.listenDoor), ("Speak", library.speakDoor)])
        }
    }

    func testListening() {
        startListening()
        let toggle = app.buttons[AXID.Listening.toggle]
        sweep("ready") { check([("Listen", toggle)]) }
        toggle.tap()
        let verse = app.buttons[AXID.Listening.verse("46.13.4#1")]
        XCTAssertTrue(verse.waitForExistence(timeout: 40))
        let mark = app.buttons[AXID.Listening.mark], note = app.buttons[AXID.Listening.note]
        mark.tap()
        sweep("verse") { check([("Mark", mark), ("Note", note), ("Verse row", verse), ("Finish", app.buttons[AXID.Listening.finish])]) }
        note.tap()
        XCTAssertTrue(app.element(AXID.Heard.noteField).waitForExistence(timeout: 5))
        sweep("note") { check([("Note", app.element(AXID.Heard.noteField)), ("Save", app.buttons[AXID.Heard.noteSave])]) }
        app.buttons[AXID.Heard.noteSave].tap()
        let finish = app.buttons[AXID.Listening.finish]
        XCTAssertTrue(waitUntil { finish.isHittable })
        finish.tap()
        XCTAssertTrue(app.staticTexts[AXID.Heard.title].waitForExistence(timeout: 10))
        sweep("saved") { check([("Title", app.staticTexts[AXID.Heard.title]), ("Share", app.buttons[AXID.Heard.share])]) }
        app.buttons[AXID.Heard.verse("43.3.16#1")].tap()
        sweep("saved-verse") {
            XCTAssertTrue(app.element(AXID.Bible.verse).exists || app.element(AXID.VersePane.root).exists)
        }
    }

    func testScriptureBesideScript() throws {
        bibleFile = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"]
        try XCTSkipIf(bibleFile == nil, "RECITO_BIBLE_EPUB is not set")
        launchScriptReader(scripture: .bibleText)
        reader.cueChip.tap()
        let verse = app.element(AXID.Bible.verse)
        XCTAssertTrue(verse.waitForExistence(timeout: 10))
        sweep("reader") { check([("Close verse", app.buttons[AXID.Bible.close])]) }
    }

    private func startListening() {
        let application = XCUIApplication()
        application.launchArguments = ["-uitest", "-noAnimations", "-seed", "samples", "-reset"]
        application.launchEnvironment["RECITO_BIBLE_EPUB"] = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"]
        application.launchEnvironment["RECITO_FAKE_SPEECH_WORDS"] = """
        Hermanos leamos Juan capítulo 3 versículo 16 donde vemos cuánto nos ama Dios \
        y ahora vamos a primera de Corintios 13 4 al 7 para ver qué es el amor
        """
        application.launch()
        app = application
        ControlLookup.find(in: app, id: AXID.Listening.open, label: "Listen").tap()
        XCTAssertTrue(app.buttons[AXID.Listening.toggle].waitForExistence(timeout: 10))
    }

    /// Runs `body` in every hold, then returns to closed and upright.
    private func sweep(_ screen: String, _ body: () -> Void) {
        for hold in Hold.all {
            XCUIDevice.shared.hinge?.angle = hold.degrees * .pi / 180
            XCUIDevice.shared.orientation = hold.orientation
            waitForStableFrame()
            XCTContext.runActivity(named: "HOLD \(screen) \(hold.name) \(window.frame.size)") { _ in
                body()
                screenshot("duo-\(screen)-\(hold.name)")
            }
        }
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.hinge?.angle = 0
        waitForStableFrame()
    }

    private func check(_ named: [(String, XCUIElement)]) {
        // The window settles before its content does.
        waitUntil(timeout: 5) { named.allSatisfy { $0.1.exists && window.frame.contains($0.1.frame) } }
        for (name, element) in named {
            assertHittable(element, name)
            assertInsideWindow(element, name)
        }
        assertNoOverlap(named)
    }
}
