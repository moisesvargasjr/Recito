//
//  LibraryUITests.swift
//  RecitoUITests
//

import XCTest

final class LibraryUITests: RecitoUITestCase {

    func testSeededCardsAreVisible() {
        launch(seed: .many)
        library.waitForLoad()
        assertHittable(library.listenDoor, "Listen door")
        assertHittable(library.speakDoor, "Speak door")
        assertHittable(library.card(1), "first card")
        XCTAssertGreaterThanOrEqual(library.cardCount, 2)
        screenshot()
    }

    func testSearchFiltersAndClearRestores() {
        launch(seed: .many)
        library.waitForLoad()
        XCTAssertTrue(library.card(1).waitForExistence(timeout: 10))

        library.search("Talk 07")
        XCTAssertTrue(library.card(7).waitForExistence(timeout: 10), "matching card should remain")
        XCTAssertFalse(library.card(1).exists, "non-matching card should be filtered out")
        screenshot("filtered")

        library.clearSearch()
        XCTAssertTrue(library.card(1).waitForExistence(timeout: 10), "clearing search restores the grid")
    }

    func testSearchWithNoMatchesShowsEmptyState() {
        launch(seed: .many)
        library.waitForLoad()
        library.search("zzzzqqq")
        XCTAssertTrue(library.emptyState.waitForExistence(timeout: 2), "library.emptyState exposed")
    }

    func testSpeakDoorOffersImport() {
        launch(seed: .samples)
        library.waitForLoad()
        let sheet = library.openImport()
        XCTAssertTrue(sheet.waitForLoad(), "Import sheet should open")
        assertHittable(sheet.cancel, "Import Cancel")
    }

    func testFilterSeparatesHeardFromMine() {
        launch(seed: .samples)
        library.waitForLoad()
        app.buttons["Heard"].firstMatch.tap()
        XCTAssertTrue(library.emptyState.waitForExistence(timeout: 5), "nothing heard yet")
        app.buttons["Mine"].firstMatch.tap()
        XCTAssertTrue(library.card(1).waitForExistence(timeout: 5))
    }

    func testTextAndDisplayOpens() {
        launch(seed: .samples)
        library.waitForLoad()
        let sheet = library.openTextDisplay()
        XCTAssertTrue(sheet.waitForLoad(), "Text & Display sheet should open")
        assertHittable(sheet.done, "Text & Display Done")
        sheet.done.tap()
        XCTAssertTrue(library.root.waitForExistence(timeout: 5))
    }

    func testContextMenuEditOpensEditSheet() {
        launch(seed: .many)
        library.waitForLoad()
        library.card(1).press(forDuration: 1.0)
        let edit = app.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "context menu should offer Edit")
        edit.tap()
        XCTAssertTrue(EditSheetScreen(app: app).waitForLoad())
    }

    func testContextMenuDeleteRemovesCard() {
        launch(seed: .many)
        library.waitForLoad()
        XCTAssertTrue(library.card(2).waitForExistence(timeout: 10))
        library.card(2).press(forDuration: 1.0)
        let delete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "context menu should offer Delete")
        delete.tap()
        wait(for: library.card(2), "exists == false")
    }

    func testShowHiddenRevealsHiddenTalks() {
        launch(seed: .mixedHidden)
        library.waitForLoad()
        XCTAssertTrue(library.card(1).waitForExistence(timeout: 10))
        XCTAssertFalse(library.card(2).exists, "hidden talk must not show by default")

        library.toggleShowHidden()
        XCTAssertTrue(library.card(2).waitForExistence(timeout: 10), "Show Hidden reveals talk 2")
        screenshot()
    }

    func testEmptySeedShowsImport() {
        launch(seed: .empty)
        library.waitForLoad()
        assertHittable(library.emptyStateImport, "empty-state Import")
        XCTAssertTrue(library.emptyState.waitForExistence(timeout: 2), "library.emptyState exposed")
        library.emptyStateImport.tap()
        XCTAssertTrue(ImportSheetScreen(app: app).waitForLoad())
    }

    func testGridColumnsMatchDisplay() {
        launch(seed: .many)
        library.waitForLoad()
        let values = diag(AXID.Library.grid)
        guard let columns = values["columns"].flatMap(Int.init) else {
            return XCTFail("grid has no columns diagnostic: \(values)")
        }
        switch displayKind {
        case .outer: XCTAssertEqual(columns, 1, "cover display shows 1 column")
        case .inner: XCTAssertEqual(columns, 2, "inner display shows 2 columns")
        }
        screenshot()
    }
}
