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
    ])
    func spokenForms(text: String, expected: String) {
        #expect(detect(text) == [expected])
    }

    @Test(arguments: [
        "Juan tiene 3 hijos y Marcos llegó a las 7:30",
        "gasté 300, 400 dólares, éramos 40 hermanos",
        "los hechos son claros, dos veces",
        "versículo 10",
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
