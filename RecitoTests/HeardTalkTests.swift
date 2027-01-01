//
//  HeardTalkTests.swift
//  RecitoTests
//

import CoreGraphics
import Foundation
import Testing
@testable import Recito

@MainActor
struct HeardTalkTests {
    private func verse(_ number: Int = 16) -> HeardVerse {
        let citation = ScriptureCitation(
            rawText: "Juan 3:\(number)", bookCanonical: "john", chapter: 3,
            verseStart: number, verseEnd: nil, displayShort: "Juan 3:\(number)"
        )
        return HeardVerse(id: "43.3.\(number)#1", citation: citation, url: JWLibraryLinker().url(for: citation), heardAt: 4)
    }

    private func talk(_ title: String = "Sunday morning", at seconds: TimeInterval = 1_000, note: String = "") -> HeardTalk {
        HeardTalk(
            id: UUID(), title: title, startedAt: Date(timeIntervalSince1970: seconds), duration: 60,
            verses: [verse()], moments: [.init(id: UUID(), time: 65, quote: "algo dicho", note: note)],
            transcript: [.init(time: 0, text: "Buenos días hermanos")]
        )
    }

    // MARK: Model

    @Test(arguments: [(9, "Sunday morning"), (13, "Sunday afternoon"), (19, "Sunday evening")])
    func titleFromTheClock(hour: Int, expected: String) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: hour)))
        #expect(HeardTalk.defaultTitle(for: date, calendar: calendar, locale: Locale(identifier: "en_US")) == expected)
    }

    @Test func labelsAndSearch() {
        var heard = talk(note: "balance")
        #expect(heard.contentsLabel == "1 verse · 1 mark")
        heard.verses.append(verse(17))
        #expect(heard.contentsLabel == "2 verses · 1 mark")
        for query in ["sunday", "juan 3", "BALANCE", "dicho", "hermanos"] { #expect(heard.matches(query), "\(query)") }
        #expect(!heard.matches("romanos"))
    }

    @Test func shareTextHasEverything() {
        let text = talk(note: "balance").shareText
        for part in ["Sunday morning", "1:05  algo dicho", "Note: balance", "Juan 3:16", "jw.org/finder", "Buenos días"] {
            #expect(text.contains(part), "\(part)")
        }
    }

    @Test func detailsAreKeptSearchedAndShared() {
        let heard = talk().with(.init(title: " ", speaker: " Orador Ejemplo ", congregation: "Norte", notes: "Visita"))
        #expect(heard.title == "Sunday morning", "a blank title keeps the old one")
        #expect(heard.byline == "Orador Ejemplo · Norte")
        for query in ["ejemplo", "norte", "visita"] { #expect(heard.matches(query)) }
        for part in ["Orador Ejemplo · Norte", "NOTES\nVisita"] { #expect(heard.shareText.contains(part)) }
        #expect(heard.with(.init(title: "Otro")).byline == nil)
    }

    @Test func talksSavedBeforeDetailsStillOpen() throws {
        let data = try JSONEncoder().encode(talk())
        #expect(!String(decoding: data, as: UTF8.self).contains("speaker"), "absent, as in older files")
        #expect(try JSONDecoder().decode(HeardTalk.self, from: data).speaker == nil)
    }

    @Test func elapsedTimes() {
        #expect(TimeFormat.elapsed(7.9) == "0:07")
        #expect(TimeFormat.elapsed(1458) == "24:18")
        #expect(TimeFormat.elapsed(3729) == "1:02:09")
    }

    // MARK: Store

    @Test func survivesARelaunchAndDeletes() {
        let dir = TempDir(); defer { dir.tearDown() }
        let store = HeardTalkStore(directory: dir.url)
        let old = talk("Old", at: 1_000), new = talk("New", at: 2_000)
        store.save(old)
        store.save(new)
        var renamed = old
        renamed.title = "Renamed"
        store.save(renamed)
        store.flush()
        let relaunched = HeardTalkStore(directory: dir.url)
        #expect(relaunched.talks == [new, renamed])
        relaunched.delete(new.id)
        relaunched.flush()
        #expect(HeardTalkStore(directory: dir.url).talks == [renamed])
    }

    @Test func oneDamagedFileDoesNotHideTheRest() throws {
        let dir = TempDir(); defer { dir.tearDown() }
        let store = HeardTalkStore(directory: dir.url)
        store.save(talk())
        store.flush()
        let damaged = dir.url.appendingPathComponent("broken.json")
        try Data("{".utf8).write(to: damaged)
        #expect(HeardTalkStore(directory: dir.url).talks.count == 1)
        #expect(FileManager.default.fileExists(atPath: damaged.path), "left for recovery")
    }

    // MARK: Home

    @Test func homeMixesFiltersAndSearches() {
        let mine = Talk(title: "Patience", sourceText: "x", lastOpenedAt: Date(timeIntervalSince1970: 1_500))
        let heard = [talk("New", at: 2_000), talk("Old", at: 1_000)]
        let model = LibraryViewModel()
        #expect(model.displayItems(talks: [mine], heard: heard) == [.heard(heard[0]), .mine(mine), .heard(heard[1])])
        model.filter = .heard
        #expect(model.displayItems(talks: [mine], heard: heard).count == 2)
        model.filter = .mine
        #expect(model.displayItems(talks: [mine], heard: heard) == [.mine(mine)])
        model.filter = .all
        model.searchText = "hermanos"
        #expect(model.displayItems(talks: [mine], heard: heard).count == 2, "searches transcripts")
    }

    @Test func homeColumns() {
        #expect(HomeColumns.make(containerWidth: 402, isRegular: false, divisions: []).count == 1)
        #expect(HomeColumns.make(containerWidth: 750, isRegular: false, divisions: []).count == 2)
        #expect(HomeColumns.make(containerWidth: 669, isRegular: true, divisions: []).count == 2)
        let fold = CGRect(x: 465, y: 0, width: 21, height: 600)
        let split = HomeColumns.make(containerWidth: 951, isRegular: true, divisions: [fold])
        #expect(split.count == 2 && split.split != nil)
    }
}
