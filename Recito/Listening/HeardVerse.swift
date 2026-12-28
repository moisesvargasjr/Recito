//
//  HeardVerse.swift
//  Recito
//
//  A verse card in Listening mode: a spoken reference in Recito's own citation
//  type, so the existing linker and verse pane work unchanged.
//

import Foundation

struct HeardVerse: Identifiable, Codable, Equatable {
    /// Stable while the recognizer refines the phrase, so cards don't flicker.
    let id: String
    let citation: ScriptureCitation
    let url: URL?
    let heardAt: TimeInterval

    /// The same card pointing at another passage, after a fix by hand.
    func moved(to citation: ScriptureCitation, linker: ScriptureLinker = JWLibraryLinker()) -> HeardVerse {
        HeardVerse(id: id, citation: citation, url: linker.url(for: citation), heardAt: heardAt)
    }

    static func cards(from references: [SpokenReference], linker: ScriptureLinker) -> [HeardVerse] {
        var seen: [String: Int] = [:]
        return references.compactMap { ref in
            guard BibleBookCatalog.books.indices.contains(ref.book - 1) else { return nil }
            let key = "\(ref.book).\(ref.chapter).\(ref.verseStart)"
            seen[key, default: 0] += 1
            let citation = ScriptureCitation(ref)
            return HeardVerse(
                id: "\(key)#\(seen[key, default: 1])",
                citation: citation,
                url: linker.url(for: citation),
                heardAt: ref.time
            )
        }
    }
}

extension ScriptureCitation {
    /// `ref.book` must be 1...66.
    init(_ ref: SpokenReference) {
        self.init(
            rawText: ref.display,
            bookCanonical: BibleBookCatalog.books[ref.book - 1].canonical,
            chapter: ref.chapter,
            verseStart: ref.verseStart,
            verseEnd: ref.verseEnd,
            displayShort: ref.display
        )
    }
}
