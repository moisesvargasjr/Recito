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

    @Test func landscapePhoneIsSideBySide() throws {
        let p = plan(760, 330)
        let verse = try #require(p.verse)
        #expect(verse.maxX == p.list.minX && p.list.maxX == 760)
    }

    @Test func tabletopPutsVerseUprightAndControlsBelowTheHinge() {
        let hinge = CGRect(x: 0, y: 340, width: 600, height: 20)
        let p = plan(600, 700, folds: [hinge], active: [hinge])
        #expect(p.verse?.maxY == 340)
        #expect(p.list.minY == 360)
        #expect(plan(600, 700, folds: [hinge], active: [hinge], verse: false).list.minY == 360)
    }

    @Test func splitFollowsAVerticalFold() {
        let fold = CGRect(x: 440, y: 0, width: 20, height: 650)
        let p = plan(900, 650, folds: [fold])
        #expect(p.verse?.maxX == 440)
        #expect(p.list.minX == 460)
    }
}
