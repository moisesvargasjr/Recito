//
//  SpokenReferenceDetectorTests.swift
//  RecitoTests
//

import Testing
@testable import Recito

struct SpokenReferenceDetectorTests {
    private func detect(_ segments: String...) -> [String] {
        var detector = SpokenReferenceDetector()
        var found: [SpokenReference] = []
        for (i, text) in segments.enumerated() { found += detector.add(text, at: Double(i) * 10) }
        found += detector.add("", at: Double(segments.count) * 10, holdback: 0)
        return found.map(\.display)
    }

    @Test(arguments: [
        ("Leamos Juan 3:16 por favor", "Juan 3:16"),
        ("vamos a primera de Corintios 13, 4 al 7", "1 Corintios 13:4-7"),
        ("segunda a Timoteo capítulo 3 versículos 16 y 17", "2 Timoteo 3:16, 17"),
        ("como dice Salmo 83:18", "Salmos 83:18"),
        ("Judas 3 dice", "Judas 1:3"),
        ("Hechos capítulo cuatro versículo veinte", "Hechos 4:20"),
        ("primera de Juan cinco siete", "1 Juan 5:7"),
        ("1ª de Juan 5:7", "1 Juan 5:7"),
        ("1.ª de Juan 5:7", "1 Juan 5:7"),
        ("1ra de Juan 5:7", "1 Juan 5:7"),
        ("1era de Juan 5 7", "1 Juan 5:7"),
        ("Abran Pedro 2, 1ria Pedro 2.9.", "1 Pedro 2:9"),
        ("Juan 173 dice", "Juan 17:3"),
        ("2da de Pedro 3:9", "2 Pedro 3:9"),
        ("la primera carta del apóstol Juan capítulo 5 versículo 7", "1 Juan 5:7"),
        ("Juan tres dieciséis", "Juan 3:16"),
        ("Salmo treinta y siete once", "Salmos 37:11"),
        ("Salmo ciento diecinueve ciento cinco", "Salmos 119:105"),
        ("Isaías cuarenta y uno diez", "Isaías 41:10"),
        ("Mateo 5 versículos treinta y treinta y uno", "Mateo 5:30, 31"),
    ])
    func spokenForms(text: String, expected: String) {
        #expect(detect(text) == [expected])
    }

    @Test(arguments: [
        "Juan tiene 3 hijos y Marcos llegó a las 7:30",
        "gasté 300, 400 dólares, éramos 40 hermanos",
        "los hechos son claros, dos veces",
        "versículo 10",
        "Juan dos veces lo dijo",
        "Judas tres hermanos vinieron",
        "Daniel mil novecientos catorce",
    ])
    func ordinaryNumbersAreNotVerses(text: String) {
        #expect(detect(text).isEmpty)
    }

    @Test func verseArrivesInALaterSegment() {
        #expect(detect("Vamos a Mateo, capítulo número", "22 Mateo, capítulo número 22. Alguien nos lee el versículo",
                       "39, Mateo 22, el versículo número 39") == ["Mateo 22:39"])
    }

    @Test func mishearsBookNames() {
        #expect(detect("la carta a los filideses capítulo 1, versículo 10") == ["Filipenses 1:10"])
        #expect(detect("Primera a los testionicenses. Vamos a leer el capítulo 5 y el versículo número 13")
                == ["1 Tesalonicenses 5:13"])
    }

    @Test func impossibleChapterIsSplit() {
        #expect(detect("dice Eclesiastés 46") == ["Eclesiastés 4:6"])
    }

    @Test func bookAndChapterCarryOver() {
        #expect(detect("Eclesiastés 4:6", "ahí mismo, ahora el versículo 9 y 10")
                == ["Eclesiastés 4:6", "Eclesiastés 4:9, 10"])
    }

    @Test func verseNumberIsNotTheNextBooksOrdinal() {
        #expect(detect("Juan 3:16 y Juan 17:3 Juan 14:6") == ["Juan 3:16", "Juan 17:3", "Juan 14:6"])
        #expect(detect("Romanos 5:8 y luego 1 Juan 4:8") == ["Romanos 5:8", "1 Juan 4:8"])
    }

    @Test func impossibleVersesAreRepairedOrDropped() {
        #expect(detect("abran Filipenses cuatro", "46") == ["Filipenses 4:6"])
        #expect(detect("Filipenses 4:6, repito, Filipenses 4 46") == ["Filipenses 4:6"], "not a second verse")
        #expect(detect("Filipenses 4:57").isEmpty)
        #expect(detect("Filipenses 4 22 al 40") == ["Filipenses 4:22"])
    }

    @Test func verseCountsCoverTheBible() {
        #expect(SpokenReferenceDetector.catalog.allSatisfy { book in
            VerseCounts.count(book: book.number, chapter: book.chapters) != nil
                && VerseCounts.count(book: book.number, chapter: book.chapters + 1) == nil
        })
        #expect(VerseCounts.count(book: 19, chapter: 119) == 176)
        #expect(VerseCounts.count(book: 67, chapter: 1) == nil)
    }

    @Test func ordinalInOrdinarySpeechIsNotABook() {
        #expect(detect("la primera vez que leímos Juan 3:16") == ["Juan 3:16"])
    }

    @Test func correctionMovesTheContext() {
        var detector = SpokenReferenceDetector()
        _ = detector.add("Juan 5:7", at: 0, holdback: 0)
        detector.moveContext(from: (43, 5), to: (62, 5), at: 1)
        #expect(detector.add("versículo 9", at: 5, holdback: 0).map(\.display) == ["1 Juan 5:9"])
        #expect(detector.add("Juan 3 versículo 16", at: 6, holdback: 0).map(\.display) == ["Juan 3:16"], "another chapter")
        #expect(detector.add("Juan 5:24", at: 7, holdback: 0).map(\.display) == ["Juan 5:24"], "named in full")
    }

    @Test func contextExpires() {
        var detector = SpokenReferenceDetector()
        _ = detector.add("Eclesiastés 4:6", at: 0, holdback: 0)
        #expect(detector.add("versículo 9", at: 601, holdback: 0).isEmpty)
    }

    @Test func repeatsShowAgainOnlyMuchLater() {
        var detector = SpokenReferenceDetector()
        #expect(detector.add("Juan 3:16", at: 0, holdback: 0).count == 1)
        #expect(detector.add("Juan 3:16", at: 60, holdback: 0).isEmpty)
        #expect(detector.add("Juan 3:16", at: 200, holdback: 0).count == 1)
    }
}
