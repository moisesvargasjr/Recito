//
//  SpokenReferenceDetector.swift
//  Recito
//
//  Turns a live Spanish transcript into Bible references. Unlike Recito's
//  ScriptureDetector (written "Juan 3:16" form), this handles how references are
//  *spoken*: book, chapter and verse arriving separately, misheard book names,
//  a lost chapter:verse separator, and "versículo 10" with the book left implicit.
//
//  A value type on purpose: LiveReferenceTracker copies it to try out text the
//  recognizer may still revise, without disturbing the settled state.
//

import Foundation

nonisolated struct SpokenReference: Equatable, Sendable {
    let book: Int          // 1...66
    let bookName: String
    let chapter: Int
    let verseStart: Int
    var verseEnd: Int?
    let time: TimeInterval

    var display: String {
        "\(bookName) \(chapter):\(verseStart)" + (verseEnd.map { $0 == verseStart + 1 ? ", \($0)" : "-\($0)" } ?? "")
    }

    /// Same passage, ignoring when it was heard and how far the range extends.
    func isSamePassage(as other: SpokenReference) -> Bool {
        book == other.book && chapter == other.chapter && verseStart == other.verseStart
    }
}

nonisolated struct SpokenReferenceDetector {
    private struct Book { let key: String; let ordinal: Int; let number: Int; let name: String; let chapters: Int }
    private struct Move { let from: (book: Int, chapter: Int); let book: Book; let chapter: Int; let time: Double }
    private struct Token { let text: String; let time: Double }

    /// How long "versículo 10" can still refer back to the last book and chapter.
    var contextLifetime: TimeInterval = 600
    /// Don't show the same verse again within this window.
    var repeatWindow: TimeInterval = 180

    private var tokens: [Token] = []
    private var book: Book?
    private var chapter: Int?
    private var contextTime = -Double.infinity
    private var moved: Move?
    private var next = 0
    /// Last word already used as a chapter or verse; it can't also be the "3" in
    /// "3 Juan".
    private var lastUsed = -1
    private var shown: [SpokenReference] = []

    /// Words of context a reference may need after its first word.
    static let fullLookahead = 12
    /// Words before the cursor still consulted for "primera a los ...".
    private static let lookbehind = 6
    /// What can stand between "primera" and the book: "carta del apóstol".
    private static let ordinalLinks: Set<String> = [
        "de", "del", "a", "al", "los", "las", "la", "el", "carta", "epistola", "libro", "apostol", "hermanos", "segun",
        "ª", "º", // "1.ª" arrives as two words
    ]

    /// Adds text and returns the references it completes. The last `holdback`
    /// words wait for more context; pass 0 once the speaker has paused.
    mutating func add(_ text: String, at time: TimeInterval, holdback: Int = fullLookahead) -> [SpokenReference] {
        tokens += Self.tokenize(text).map { Token(text: $0, time: time) }
        var out: [SpokenReference] = []
        let limit = max(next, tokens.count - holdback)
        while next < limit {
            var cursor = next
            let found = step(&cursor)
            if cursor > next + 1 { lastUsed = cursor - 1 }
            next = cursor
            if let found, remember(found) { out.append(found) }
        }
        trim()
        return out
    }

    /// Drops words nothing will look at again, so a long talk stays small.
    private mutating func trim() {
        let stale = min(next, tokens.count) - Self.lookbehind
        guard stale > 0 else { return }
        tokens.removeFirst(stale)
        next -= stale
        lastUsed -= stale
    }

    /// A wrong passage was fixed by hand at `time`: "versículo 9" after it belongs
    /// to the right one. Kept as a rule, since the words that named the wrong one
    /// may still be waiting to settle. Naming the book in full is still believed.
    mutating func moveContext(
        from: (book: Int, chapter: Int), to: (book: Int, chapter: Int), at time: TimeInterval
    ) {
        guard let target = Self.books.first(where: { $0.number == to.book }) else { return }
        moved = Move(from: from, book: target, chapter: to.chapter, time: time)
    }

    /// Book names and chapter counts in Bible order, for picking a passage.
    static let catalog: [(number: Int, name: String, chapters: Int)] = books
        .filter { $0.key != "salmo" }
        .map { ($0.number, $0.name, $0.chapters) }

    // MARK: - Parsing

    private mutating func step(_ i: inout Int) -> SpokenReference? {
        let t = tokens[i]
        defer { i += 1 }

        if let found = matchBook(at: i) {
            book = found
            chapter = nil
            contextTime = t.time
            // "Efesios 5 28", "Juan capítulo 3"
            guard let (c, at) = number(after: i, skipping: ["numero", "capitulo"], maxGap: 2) else { return nil }
            if found.chapters == 1 {
                chapter = 1
                i = at
                return make(1, c, at, t.time)
            }
            if c <= found.chapters {
                chapter = c
                i = at
                if let (v, vAt) = number(after: at, skipping: [], maxGap: 0) {
                    i = vAt
                    return make(c, v, vAt, t.time)
                }
                return nil
            }
            // Separator lost: "Eclesiastés 46" can't be a chapter, so it's 4:6.
            if let (sc, sv) = split(c, book: found) {
                chapter = sc
                i = at
                return make(sc, sv, at, t.time)
            }
            return nil
        }

        guard let current = book, t.time - contextTime <= contextLifetime else { return nil }

        if t.text == "capitulo", let (c, at) = number(after: i, skipping: ["numero"], maxGap: 1), c <= current.chapters {
            chapter = c
            contextTime = t.time
            i = at
        } else if ["versiculo", "versiculos", "verso"].contains(t.text), let c = chapter,
                  let (v, at) = number(after: i, skipping: ["numero", "el"], maxGap: 2) {
            contextTime = t.time
            i = at
            if let moved, moved.from == (current.number, c), t.time - moved.time <= contextLifetime {
                return make(moved.chapter, v, at, t.time, in: moved.book)
            }
            return make(c, v, at, t.time)
        }
        return nil
    }

    private func make(_ c: Int, _ v: Int, _ at: Int, _ time: Double, in other: Book? = nil) -> SpokenReference? {
        guard let book = other ?? book, let last = VerseCounts.count(book: book.number, chapter: c),
              let v = Self.possible(v, chapter: c, last: last) else { return nil }
        var end: Int?
        // "28 y 29", "4 al 7", "16 y el 17"
        if at + 1 < tokens.count {
            let link = tokens[at + 1].text
            if link == "y" || link == "al" || link == "a",
               let (e, _) = number(after: at + 1, skipping: ["el", "versiculo"], maxGap: 1),
               link == "y" ? e == v + 1 : (e > v && e <= last) { end = e }
        }
        return SpokenReference(book: book.number, bookName: book.name, chapter: c, verseStart: v, verseEnd: end, time: time)
    }

    /// "4:6" is sometimes heard as "46" after the chapter was already said, giving
    /// 4:46. Nil when there's no such verse and no way to tell what was meant.
    private static func possible(_ v: Int, chapter: Int, last: Int) -> Int? {
        if (1...last).contains(v) { return v }
        let heard = String(v), lead = String(chapter)
        guard heard.hasPrefix(lead), let rest = Int(heard.dropFirst(lead.count)), (1...last).contains(rest) else { return nil }
        return rest
    }

    private func number(after i: Int, skipping: Set<String>, maxGap: Int) -> (Int, Int)? {
        var j = i + 1, gap = 0
        while j < tokens.count {
            if let n = Self.value(tokens[j].text) { return n > 0 ? (n, j) : nil }
            guard gap < maxGap, skipping.contains(tokens[j].text) else { return nil }
            gap += 1; j += 1
        }
        return nil
    }

    private func split(_ n: Int, book: Book) -> (Int, Int)? {
        let s = String(n)
        guard s.count >= 2 else { return nil }
        for cut in stride(from: s.count - 1, to: 0, by: -1) {
            if let c = Int(s.prefix(cut)), let v = Int(s.dropFirst(cut)),
               let last = VerseCounts.count(book: book.number, chapter: c), (1...last).contains(v) { return (c, v) }
        }
        return nil
    }

    private func matchBook(at i: Int) -> Book? {
        let word = tokens[i].text
        var candidates = Self.books.filter { $0.key == word }
        if candidates.isEmpty {
            // Misheard name: accept only if chapter/verse talk follows shortly.
            guard word.count >= 8, Self.value(word) == nil, referenceFollows(i) else { return nil }
            let allowed = word.count >= 12 ? 3 : 2
            let scored = Self.books.filter { $0.key.count >= 7 }.map { ($0, Self.distance(word, $0.key)) }
            guard let best = scored.map(\.1).min(), best <= allowed else { return nil }
            candidates = scored.filter { $0.1 == best }.map(\.0)
            guard Set(candidates.map(\.key)).count == 1 else { return nil }
        } else if Self.alsoOrdinaryWords.contains(word), !referenceFollows(i, within: 3),
                  !spokenNumberFollows(i, book: candidates) {
            return nil
        }
        // "primera a los Tesalonicenses", "2 Timoteo"
        var ordinal = 0
        for j in stride(from: i - 1, through: max(0, i - Self.lookbehind), by: -1) where j > lastUsed {
            let word = tokens[j].text
            if let o = Self.ordinal(word) { ordinal = o; break }
            guard Self.ordinalLinks.contains(word) else { break }
        }
        return candidates.first { $0.ordinal == ordinal } ?? candidates.first { $0.ordinal == 0 }
    }

    private func referenceFollows(_ i: Int, within: Int = 8) -> Bool {
        tokens.dropFirst(i + 1).prefix(within).contains {
            ["capitulo", "versiculo", "versiculos"].contains($0.text) || Int($0.text) != nil
        }
    }

    /// "Juan cinco siete". Spelled-out numbers are common in ordinary speech, so
    /// the number must come right after the name, and "Judas tres" doesn't count.
    private func spokenNumberFollows(_ i: Int, book candidates: [Book]) -> Bool {
        guard candidates.contains(where: { $0.chapters > 1 }), i + 1 < tokens.count else { return false }
        return Self.value(tokens[i + 1].text) != nil
    }

    private mutating func remember(_ ref: SpokenReference) -> Bool {
        if shown.contains(where: {
            $0.isSamePassage(as: ref) && ref.time - $0.time < repeatWindow
        }) { return false }
        shown.append(ref)
        return true
    }

    // MARK: - Text

    private static func tokenize(_ text: String) -> [String] {
        joinNumberWords(
            text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
                .lowercased()
                .split { !$0.isLetter && !$0.isNumber }
                .map(String.init)
        )
    }

    /// "treinta y siete" is 37 and "ciento diecinueve" is 119; "tres cuatro"
    /// stays two numbers.
    private static func joinNumberWords(_ words: [String]) -> [String] {
        var out: [String] = []
        var i = 0
        while i < words.count {
            let hasHundred = words[i] == "ciento"
            let start = hasHundred ? i + 1 : i
            guard start < words.count, let small = numberWords[words[start]], small < 100 else {
                out.append(hasHundred ? "100" : words[i])
                i += 1
                continue
            }
            var total = small, end = start + 1
            if small >= 30, small % 10 == 0, start + 2 < words.count, words[start + 1] == "y",
               let unit = words[start + 2] == "uno" ? 1 : numberWords[words[start + 2]], unit < 10 {
                total += unit
                end = start + 3
            }
            out.append(hasHundred ? String(100 + total) : end > start + 1 ? String(total) : words[start])
            i = end
        }
        return out
    }

    /// "primera", "1", and however the recognizer abbreviates it: "1ª", "1ra",
    /// "1era", even "1ria".
    private static func ordinal(_ word: String) -> Int? {
        if let known = ordinals[word] { return known }
        guard let digit = word.first?.wholeNumberValue, (1...3).contains(digit), word.count <= 5 else { return nil }
        let ending = word.dropFirst()
        guard ending.allSatisfy(\.isLetter), ["a", "o", "ª", "º", "er"].contains(where: ending.hasSuffix) else { return nil }
        return digit
    }

    private static func value(_ s: String) -> Int? { Int(s) ?? numberWords[s] }

    private static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var row = Array(0...b.count)
        for i in 1...a.count {
            var diagonal = row[0]
            row[0] = i
            for j in 1...b.count {
                let above = row[j]
                row[j] = min(above + 1, row[j - 1] + 1, diagonal + (a[i - 1] == b[j - 1] ? 0 : 1))
                diagonal = above
            }
        }
        return row[b.count]
    }

    /// No "uno"/"una": they're almost always just words, not verse numbers.
    private static let numberWords: [String: Int] = [
        "dos": 2, "tres": 3, "cuatro": 4, "cinco": 5, "seis": 6, "siete": 7, "ocho": 8, "nueve": 9, "diez": 10,
        "once": 11, "doce": 12, "trece": 13, "catorce": 14, "quince": 15, "dieciseis": 16, "diecisiete": 17,
        "dieciocho": 18, "diecinueve": 19, "veinte": 20, "veintiuno": 21, "veintidos": 22, "veintitres": 23,
        "veinticuatro": 24, "veinticinco": 25, "veintiseis": 26, "veintisiete": 27, "veintiocho": 28,
        "veintinueve": 29, "treinta": 30, "cuarenta": 40, "cincuenta": 50, "sesenta": 60, "setenta": 70,
        "ochenta": 80, "noventa": 90, "cien": 100,
    ]
    private static let ordinals = [
        "1": 1, "primera": 1, "primero": 1, "primer": 1, "2": 2, "segunda": 2, "segundo": 2,
        "3": 3, "tercera": 3, "tercero": 3, "tercer": 3,
    ]
    private static let alsoOrdinaryWords: Set<String> = [
        "numeros", "jueces", "reyes", "hechos", "juan", "marcos", "lucas", "mateo", "santiago", "pedro", "judas",
        "daniel", "samuel", "job", "tito", "ester", "rut", "joel", "amos", "josue", "cantar", "timoteo", "romanos",
        "hebreos", "proverbios", "cronicas", "jonas", "isaias", "jeremias", "ezequiel",
    ]

    private static let books: [Book] = {
        let list: [(String, String, Int)] = [
            ("genesis", "Génesis", 50), ("exodo", "Éxodo", 40), ("levitico", "Levítico", 27), ("numeros", "Números", 36),
            ("deuteronomio", "Deuteronomio", 34), ("josue", "Josué", 24), ("jueces", "Jueces", 21), ("rut", "Rut", 4),
            ("1samuel", "1 Samuel", 31), ("2samuel", "2 Samuel", 24), ("1reyes", "1 Reyes", 22), ("2reyes", "2 Reyes", 25),
            ("1cronicas", "1 Crónicas", 29), ("2cronicas", "2 Crónicas", 36), ("esdras", "Esdras", 10),
            ("nehemias", "Nehemías", 13), ("ester", "Ester", 10), ("job", "Job", 42), ("salmos", "Salmos", 150),
            ("proverbios", "Proverbios", 31), ("eclesiastes", "Eclesiastés", 12), ("cantar", "El Cantar de los Cantares", 8),
            ("isaias", "Isaías", 66), ("jeremias", "Jeremías", 52), ("lamentaciones", "Lamentaciones", 5),
            ("ezequiel", "Ezequiel", 48), ("daniel", "Daniel", 12), ("oseas", "Oseas", 14), ("joel", "Joel", 3),
            ("amos", "Amós", 9), ("abdias", "Abdías", 1), ("jonas", "Jonás", 4), ("miqueas", "Miqueas", 7),
            ("nahum", "Nahúm", 3), ("habacuc", "Habacuc", 3), ("sofonias", "Sofonías", 3), ("ageo", "Ageo", 2),
            ("zacarias", "Zacarías", 14), ("malaquias", "Malaquías", 4), ("mateo", "Mateo", 28), ("marcos", "Marcos", 16),
            ("lucas", "Lucas", 24), ("juan", "Juan", 21), ("hechos", "Hechos", 28), ("romanos", "Romanos", 16),
            ("1corintios", "1 Corintios", 16), ("2corintios", "2 Corintios", 13), ("galatas", "Gálatas", 6),
            ("efesios", "Efesios", 6), ("filipenses", "Filipenses", 4), ("colosenses", "Colosenses", 4),
            ("1tesalonicenses", "1 Tesalonicenses", 5), ("2tesalonicenses", "2 Tesalonicenses", 3),
            ("1timoteo", "1 Timoteo", 6), ("2timoteo", "2 Timoteo", 4), ("tito", "Tito", 3), ("filemon", "Filemón", 1),
            ("hebreos", "Hebreos", 13), ("santiago", "Santiago", 5), ("1pedro", "1 Pedro", 5), ("2pedro", "2 Pedro", 3),
            ("1juan", "1 Juan", 5), ("2juan", "2 Juan", 1), ("3juan", "3 Juan", 1), ("judas", "Judas", 1),
            ("apocalipsis", "Apocalipsis", 22),
        ]
        var out: [Book] = []
        for (i, b) in list.enumerated() {
            let ordinal = b.0.first?.wholeNumberValue ?? 0
            let key = ordinal > 0 ? String(b.0.dropFirst()) : b.0
            out.append(Book(key: key, ordinal: ordinal, number: i + 1, name: b.1, chapters: b.2))
            if key == "salmos" { out.append(Book(key: "salmo", ordinal: 0, number: i + 1, name: b.1, chapters: b.2)) }
        }
        return out
    }()
}
