//
//  BibleLibraryTests.swift
//  RecitoTests
//

import Foundation
import Testing
@testable import Recito

struct ZipReaderTests {
    @Test(arguments: [true, false])
    func readsEntries(deflated: Bool) throws {
        let zip = try ZipReader(data: BibleFixture.zip([("a.txt", "hola"), ("b/c.txt", "adiós adiós adiós")], deflated: deflated))
        #expect(try zip.text("a.txt") == "hola")
        #expect(try zip.text("b/c.txt") == "adiós adiós adiós")
        #expect(try zip.text("missing") == nil)
    }

    @Test func rejectsThingsThatAreNotZips() {
        #expect(throws: ZipReader.ZipError.self) { try ZipReader(data: Data()) }
        #expect(throws: ZipReader.ZipError.self) { try ZipReader(data: Data(repeating: 7, count: 500)) }
    }

    /// Damage anywhere must be an error or wrong text, never a crash.
    @Test func survivesDamage() throws {
        let good = BibleFixture.zip([("a.txt", "hola hola hola hola")], deflated: true)
        for index in good.indices {
            for value: UInt8 in [0x00, 0xFF] {
                var bad = good
                bad[index] = value
                _ = try? ZipReader(data: bad).contents("a.txt")
            }
            _ = try? ZipReader(data: good.prefix(index)).contents("a.txt")
        }
    }
}

struct BibleChapterParserTests {
    @Test func keepsOnlyVerseText() {
        let verses = BibleChapterParser.verses(in: Data(BibleFixture.johnThree.utf8), chapter: 3)
        #expect(verses == [
            BibleVerse(number: 1, text: "Un hombre llegó."),
            BibleVerse(number: 2, text: "Habló así:\n“Ñandú y pingüino”."),
            BibleVerse(number: 4, text: "Fin."),
        ], "no footnotes, numbers or navigation; verse 3 has no text")
    }

    @Test func keepsPoetryLinesAndDropsPsalmLetters() {
        let verses = BibleChapterParser.verses(in: Data(BibleFixture.psalm.utf8), chapter: 119)
        #expect(verses.map(\.text) == ["Primera línea,\nsegunda línea.", "Otra más."])
    }
}

@MainActor
struct BibleLibraryTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func file(_ data: Data) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("picked-\(UUID().uuidString).epub")
        try data.write(to: url)
        return url
    }

    private func citation(_ start: Int, _ end: Int? = nil, book: String = "john", chapter: Int = 3) -> ScriptureCitation {
        ScriptureCitation(rawText: "x", bookCanonical: book, chapter: chapter, verseStart: start, verseEnd: end, displayShort: "x")
    }

    @Test func installsThenSurvivesARelaunchWithoutTheOriginal() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let picked = try file(BibleFixture.epub())
        let library = BibleLibrary(directory: directory.appendingPathComponent("app"))
        #expect(!library.isInstalled)
        #expect(library.passage(for: citation(1)) == nil)
        try await library.install(from: picked)
        try FileManager.default.removeItem(at: picked)

        let relaunched = BibleLibrary(directory: directory.appendingPathComponent("app"))
        #expect(relaunched.isInstalled)
        #expect(relaunched.passage(for: citation(1))?.map(\.text) == ["Un hombre llegó."])
        #expect(relaunched.passage(for: citation(1, 4))?.map(\.number) == [1, 2, 4])
        #expect(relaunched.passage(for: citation(8, 9, book: "psalms", chapter: 119))?.count == 2)
        #expect(relaunched.passage(for: citation(3)) == nil, "a verse without text")
        #expect(relaunched.passage(for: citation(1, chapter: 20)) == nil)

        try relaunched.remove()
        #expect(!relaunched.isInstalled)
        #expect(relaunched.passage(for: citation(1)) == nil)
    }

    @Test func wrongFilesAreRefusedAndTheOldOneKept() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = BibleLibrary(directory: directory.appendingPathComponent("app"))
        try await library.install(from: try file(BibleFixture.epub()))
        let other = try file(BibleFixture.epub(package: "Otro libro"))
        let english = try file(BibleFixture.epub(language: "en", package: "New World (nwt-E)"))
        let junk = try file(Data("no".utf8))
        await #expect(throws: BibleEPUB.BibleError.notTheBible) { try await library.install(from: other) }
        await #expect(throws: BibleEPUB.BibleError.notTheBible) { try await library.install(from: junk) }
        await #expect(throws: BibleEPUB.BibleError.notSpanish) { try await library.install(from: english) }
        #expect(library.isInstalled && !library.isInstalling)
        #expect(library.passage(for: citation(4)) != nil)
        let left = try FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("app").path)
        #expect(left == ["bible-es.epub"], "no temporary files left behind")
    }
}

struct BibleDownloadLinkTests {
    private func listing(_ url: String) -> Data {
        Data(#"{"files":{"S":{"EPUB":[{"title":"x","file":{"url":"\#(url)"}}]}}}"#.utf8)
    }

    @Test func readsTheCurrentAddress() {
        #expect(BibleDownloadLink.fileURL(in: listing("https://cfp2.jw-cdn.org/a/1/nwt_S.epub"))?.lastPathComponent == "nwt_S.epub")
    }

    @Test(arguments: ["https://evil.example/nwt_S.epub", "http://cfp2.jw-cdn.org/nwt_S.epub", "https://cfp2.jw-cdn.org/nwt_S.exe"])
    func refusesOtherAddresses(url: String) {
        #expect(BibleDownloadLink.fileURL(in: listing(url)) == nil)
        #expect(BibleDownloadLink.fileURL(in: Data("nope".utf8)) == nil)
    }
}
