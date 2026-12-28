//
//  ListeningLayoutPlanTests.swift
//  RecitoTests
//

import CoreGraphics
import Testing
@testable import Recito

struct ListeningLayoutPlanTests {
    private func plan(_ w: CGFloat, _ h: CGFloat, folds: [CGRect] = [], active: [CGRect] = [], verse: Bool = true) -> ListeningLayoutPlan {
        .resolve(size: CGSize(width: w, height: h), divisions: folds, activeDivisions: active, showsVerse: verse)
    }

    @Test func listFillsTheWindowWithoutAVerse() {
        let p = plan(402, 760, verse: false)
        #expect(p.verse == nil)
        #expect(p.list == CGRect(x: 0, y: 0, width: 402, height: 760))
    }

    @Test func portraitPhoneStacksVerseOnTop() throws {
        let p = plan(402, 760)
        let verse = try #require(p.verse)
        #expect(verse.width == 402 && p.list.width == 402)
        #expect(verse.maxY == p.list.minY && p.list.maxY == 760)
        #expect(verse.height > p.list.height)
    }

    @Test func titleBarGivesWayOnShortWindows() {
        #expect(plan(402, 740).showsVerseHeader)
        #expect(!plan(760, 330).showsVerseHeader, "landscape phone")
        #expect(!plan(382, 560).showsVerseHeader, "iPhone Duo cover")
    }

    @Test func shortWindowsKeepRoomForARow() {
        #expect(plan(382, 621).list.height == 266, "iPhone Duo cover")
        #expect(plan(382, 480).list.height == 240, "never more than half")
    }

    @Test func landscapePhoneIsSideBySide() throws {
        let p = plan(760, 330)
        let verse = try #require(p.verse)
        #expect(verse.maxX == p.list.minX && p.list.maxX == 760)
    }

    @Test func closedDuoOnItsSideIsSideBySide() {
        #expect(plan(590, 380).list.minX > 0)
    }

    @Test func tabletopPutsVerseUprightAndControlsBelowTheHinge() {
        let hinge = CGRect(x: 0, y: 340, width: 600, height: 20)
        let p = plan(600, 700, folds: [hinge], active: [hinge])
        #expect(p.verse?.maxY == 340)
        #expect(p.list.minY == 360)
        #expect(plan(600, 700, folds: [hinge], active: [hinge], verse: false).list.minY == 360)
        #expect(plan(600, 700, folds: [hinge], active: [hinge], verse: false).verse?.maxY == 340)
    }

    @Test func splitFollowsAVerticalFold() {
        let fold = CGRect(x: 440, y: 0, width: 20, height: 650)
        let p = plan(900, 650, folds: [fold])
        #expect(p.verse?.maxX == 440)
        #expect(p.list.minX == 460)
    }

    @Test func foldedLikeABookKeepsEverythingOffTheHinge() {
        let fold = CGRect(x: 440, y: 0, width: 20, height: 650)
        for verse in [true, false] {
            let p = plan(900, 650, folds: [fold], active: [fold], verse: verse)
            #expect(p.verse?.maxX == 440 && p.list.minX == 460)
        }
        #expect(plan(900, 650, folds: [fold], verse: false).verse == nil, "opened flat uses the whole screen")
    }
}

struct TwoPanePlanTests {
    private func plan(_ w: CGFloat, _ h: CGFloat, folds: [CGRect] = [], active: [CGRect] = []) -> TwoPanePlan? {
        .resolve(size: CGSize(width: w, height: h), divisions: folds, activeDivisions: active)
    }

    @Test func oneColumnWhenNarrowOrUpright() {
        #expect(plan(402, 760) == nil)
        #expect(plan(660, 900) == nil)
    }

    @Test func sideBySideSplitsOnTheFold() {
        let fold = CGRect(x: 440, y: 0, width: 20, height: 650)
        #expect(plan(900, 650, folds: [fold])?.first.maxX == 440)
        #expect(plan(900, 650, folds: [fold])?.second.minX == 460)
        #expect(plan(760, 330)?.second.minX == 380, "landscape phone")
    }

    @Test func standingFoldedUsesBothHalves() {
        let hinge = CGRect(x: 0, y: 340, width: 600, height: 20)
        #expect(plan(600, 700, folds: [hinge], active: [hinge])?.first.maxY == 340)
        #expect(plan(600, 700, folds: [hinge], active: [hinge])?.second.minY == 360)
        #expect(plan(600, 700, folds: [hinge], active: [hinge])?.isStacked == true)
        #expect(plan(760, 330)?.isStacked == false)
        #expect(plan(600, 700, folds: [hinge]) == nil)
    }
}
