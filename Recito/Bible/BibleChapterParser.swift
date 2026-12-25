//
//  BibleChapterParser.swift
//  Recito
//
//  Pulls plain verse text out of one chapter page of jw.org's Bible EPUB. Each
//  verse starts at an empty <span id="chapter3_verse16">; footnote marks, verse
//  numbers and headings between verses are left out.
//

import Foundation

nonisolated struct BibleVerse: Equatable, Sendable {
    let number: Int
    /// Lines of poetry and paragraph breaks are separated by "\n".
    let text: String
}

nonisolated final class BibleChapterParser: NSObject, XMLParserDelegate {
    private let chapter: Int
    private var verses: [(number: Int, lines: [String])] = []
    /// Depth inside an element whose text is not part of the verse.
    private var skipping = 0

    private init(chapter: Int) { self.chapter = chapter }

    static func verses(in page: Data, chapter: Int) -> [BibleVerse] {
        let handler = BibleChapterParser(chapter: chapter)
        let parser = XMLParser(data: page)
        parser.shouldResolveExternalEntities = false
        parser.delegate = handler
        parser.parse() // Stops early, on purpose, at the footnotes.
        return handler.verses.compactMap { verse in
            let lines = verse.lines
                .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
                .filter { !$0.isEmpty }
            // Verses missing from the oldest manuscripts have a number but no text.
            return lines.isEmpty ? nil : BibleVerse(number: verse.number, text: lines.joined(separator: "\n"))
        }
    }

    // MARK: - XMLParserDelegate

    func parser(
        _ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
        qualifiedName: String?, attributes: [String: String]
    ) {
        if skipping > 0 {
            skipping += 1
            return
        }
        let classes = Set((attributes["class"] ?? "").split(separator: " ").map(String.init))
        if classes.contains("groupFootnote") {
            parser.abortParsing()
            return
        }
        if Self.isNotVerseText(name, classes: classes, attributes: attributes) {
            skipping = 1
            return
        }
        if name == "span", let number = verseNumber(attributes["id"]) {
            verses.append((number, [""]))
        } else if name == "p", !verses.isEmpty {
            verses[verses.count - 1].lines.append("")
        }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if skipping > 0 { skipping -= 1 }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard skipping == 0, let last = verses.indices.last else { return }
        verses[last].lines[verses[last].lines.count - 1] += string
    }

    // MARK: - Private

    private static func isNotVerseText(_ name: String, classes: Set<String>, attributes: [String: String]) -> Bool {
        switch name {
        case "sup", "h1", "h2", "h3", "h4": return true          // verse numbers, headings
        case "a": return attributes["epub:type"] == "noteref"     // footnote marks
        case "span": return classes.contains("w_ch")               // chapter number
        // Navigation, psalm letters and superscriptions, closing remarks.
        case "p": return !classes.isDisjoint(with: ["w_navigation", "ss", "sd", "sw"])
        default: return false
        }
    }

    private func verseNumber(_ id: String?) -> Int? {
        let prefix = "chapter\(chapter)_verse"
        guard let id, id.hasPrefix(prefix) else { return nil }
        return Int(id.dropFirst(prefix.count))
    }
}
