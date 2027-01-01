//
//  LiveActivityUITests.swift
//  RecitoUITests
//
//  Listening mode's Live Activity after leaving the app.
//

import XCTest

final class LiveActivityUITests: RecitoUITestCase {
    func testVerseShowsOutsideTheApp() {
        let application = XCUIApplication()
        application.launchArguments = ["-uitest", "-noAnimations", "-seed", "samples", "-reset"]
        application.launchEnvironment["RECITO_BIBLE_EPUB"] = ProcessInfo.processInfo.environment["RECITO_BIBLE_EPUB"]
        application.launchEnvironment["RECITO_FAKE_SPEECH_WORDS"] = "Hermanos leamos Juan capítulo 3 versículo 16 donde vemos cuánto nos ama Dios"
        application.launch()
        app = application
        ControlLookup.find(in: app, id: AXID.Listening.open, label: "Listen").tap()
        // The screen is still sliding up; a tap now would miss the button.
        let toggle = app.buttons[AXID.Listening.toggle]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        var last = CGRect.null
        waitUntil(timeout: 5) { defer { last = toggle.frame }; return toggle.isHittable && toggle.frame == last }
        toggle.tap()
        XCTAssertTrue(app.buttons[AXID.Listening.verse("43.3.16#1")].waitForExistence(timeout: 30))
        waitUntil(timeout: 3) { false }

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        waitUntil(timeout: 4) { false }
        attach("live-home")

        // Pulling down from the top left shows the Lock Screen's content.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.001))
            .press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        let reference = springboard.staticTexts["Juan 3:16"].firstMatch
        XCTAssertTrue(reference.waitForExistence(timeout: 8), "verse on the Lock Screen")
        waitUntil(timeout: 2) { false }
        attach("live-lock")
        let mark = springboard.buttons["Mark This Moment"].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        mark.tap()
        waitUntil(timeout: 3) { false }

        app.activate()
        XCTAssertTrue(app.buttons[AXID.Listening.moment].firstMatch.waitForExistence(timeout: 10), "marked from outside")
        app.buttons[AXID.Listening.finish].tap()
        XCTAssertTrue(app.staticTexts[AXID.Heard.title].waitForExistence(timeout: 10))
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "x-duo-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
