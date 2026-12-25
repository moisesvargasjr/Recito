//
//  BibleEPUB.swift
//  Recito
//
//  Looks up verses in the Spanish New World Translation EPUB the person
//  downloaded from jw.org. Chapters are read on demand, so nothing is indexed.
//

import Foundation

nonisolated struct BibleEPUB {
    enum BibleError: LocalizedError, Equatable {
        case notTheBible, notSpanish

        var errorDescription: String? {
            switch self {
            case .notTheBible:
                return "That isn't the Bible from jw.org. Choose the file named nwt_S.epub."
            case .notSpanish:
                return "That Bible isn't in Spanish. Choose the file named nwt_S.epub."
            }
        }
    }

    private static let root = "OEBPS/"
    private let zip: ZipReader

    /// Opens the file and proves it can produce a verse.
    init(url: URL) throws {
        guard let zip = try? ZipReader(contentsOf: url),
              let package = try? zip.text(Self.root + "content.opf") else { throw BibleError.notTheBible }
        self.zip = zip
        guard package.contains("(nwt-"), !verses(book: 43, chapter: 3).isEmpty else { throw BibleError.notTheBible }
        guard package.contains("<dc:language>es</dc:language>") else { throw BibleError.notSpanish }
    }

    func verses(book: Int, chapter: Int) -> [BibleVerse] {
        // Each chapter has an index page whose links name the page with the text.
        guard let index = try? zip.text("\(Self.root)bibleversenav\(book)_\(chapter).xhtml"),
              let link = index.range(of: ##"href="[^"#/]+#chapter"##, options: .regularExpression) else { return [] }
        let page = index[link].dropFirst("href=\"".count).prefix { $0 != "#" }
        guard let data = try? zip.contents(Self.root + page) else { return [] }
        return BibleChapterParser.verses(in: data, chapter: chapter)
    }
}
