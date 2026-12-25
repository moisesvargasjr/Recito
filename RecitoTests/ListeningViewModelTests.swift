//
//  ListeningViewModelTests.swift
//  RecitoTests
//

import Foundation
import Testing
@testable import Recito

@MainActor
struct ListeningViewModelTests {
    @MainActor
    private final class Source: TranscriptReporting {
        var onTranscript: ((TranscriptUpdate) -> Void)?
        var isAvailable = true
        var authorized = true
        var startError: Error?
        var stops = 0
        func requestAuthorization() async -> Bool { authorized }
        func start(
            localeIdentifier: String,
            onWord: @escaping (RecognizedWord) -> Void,
            onLevel: @escaping (Float) -> Void,
            onStatus: @escaping (String) -> Void,
            onError: @escaping (String) -> Void
        ) async throws {
            if let startError { throw startError }
        }
        func stop() { stops += 1 }
        func hear(_ text: String, final: Bool = false) {
            onTranscript?(TranscriptUpdate(text: text, isFinal: final))
        }
    }

    private func make(_ source: Source) -> ListeningViewModel {
        ListeningViewModel(sourceFactory: { source })
    }

    @Test func newestVerseOpensByItself() async throws {
        let source = Source()
        let model = make(source)
        await model.start()
        #expect(model.phase == .listening)
        source.hear("vamos a Mateo 22:39 por favor hermano", final: true)
        #expect(model.selected?.citation.displayShort == "Mateo 22:39")
        let url = try #require(model.selected?.url?.absoluteString)
        #expect(url.contains("bible=40022039"))
        source.hear("ahora vamos a Efesios 5:28 y alguien nos lo lee")
        #expect(model.selected?.citation.displayShort == "Efesios 5:28")
        #expect(model.verses.count == 2)
    }

    @Test func closedVerseStaysClosedUntilTheNextOne() async {
        let source = Source()
        let model = make(source)
        await model.start()
        source.hear("Juan 3:16 dice lo siguiente hermanos", final: true)
        model.closeVerse()
        source.hear("porque Dios amó tanto al mundo")
        #expect(model.selected == nil)
        source.hear("ahora Romanos 5:8 dice algo parecido hermanos")
        #expect(model.selected?.citation.displayShort == "Romanos 5:8")
    }

    @Test func tappingAVerseOpensItAndTappingAgainCloses() async throws {
        let source = Source()
        let model = make(source)
        await model.start()
        source.hear("Juan 3:16 dice lo siguiente hermanos y Romanos 5:8 algo parecido hermanos míos", final: false)
        let first = try #require(model.verses.first)
        model.toggle(first.id)
        #expect(model.selected?.citation.displayShort == "Juan 3:16")
        model.toggle(first.id)
        #expect(model.selected == nil)
    }

    @Test func stopKeepsVersesAndIgnoresLateSpeech() async {
        let source = Source()
        let model = make(source)
        await model.start()
        source.hear("Juan 3:16")
        let late = source.onTranscript
        model.stop()
        #expect(model.phase == .stopped)
        #expect(model.verses.map(\.citation.displayShort) == ["Juan 3:16"])
        #expect(source.stops == 1)
        late?(TranscriptUpdate(text: "Romanos 5:8 dice algo más hermanos", isFinal: true))
        #expect(model.verses.count == 1)
        #expect(model.record?.shareText.contains("Juan 3:16") == true)
    }

    @Test func listeningAgainKeepsEarlierVerses() async {
        let source = Source()
        let model = make(source)
        await model.start()
        source.hear("Juan 3:16")
        model.stop()
        await model.start()
        source.hear("Romanos 5:8 dice algo parecido hermanos")
        #expect(model.verses.map(\.citation.displayShort) == ["Juan 3:16", "Romanos 5:8"])
    }

    @Test func explainsWhyItCannotStart() async {
        let denied = Source()
        denied.authorized = false
        let model = make(denied)
        await model.start()
        #expect(model.phase == .idle)
        #expect(model.notice?.contains("Settings") == true)

        let busy = Source()
        busy.startError = SpyStartFailure()
        let other = make(busy)
        await other.start()
        #expect(other.phase == .idle)
        #expect(other.notice?.contains("mic busy") == true)
        #expect(busy.stops == 1)

        let unavailable = ListeningViewModel(sourceFactory: { NoOpSpeechSource() })
        await unavailable.start()
        #expect(unavailable.notice != nil)
    }

    @Test func interruptionStopsAndSaysSo() async {
        let source = Source()
        let model = make(source)
        await model.start()
        model.interrupted()
        #expect(model.phase == .stopped)
        #expect(model.notice?.contains("interrupted") == true)
    }

    @Test func captionShowsRecentWordsOnly() async {
        let source = Source()
        let model = make(source)
        await model.start()
        source.hear((1...20).map { "w\($0)" }.joined(separator: " "), final: true)
        source.hear("fin")
        #expect(model.caption.hasSuffix("w20 fin"))
        #expect(model.caption.split(separator: " ").count == 14)
    }

    // MARK: Record

    private final class Saved { var talks: [HeardTalk] = [] }

    private func recording(_ source: Source, scheduler: ManualScheduler? = nil) -> (ListeningViewModel, Saved) {
        let saved = Saved()
        let scheduler = scheduler ?? ManualScheduler()
        return (ListeningViewModel(sourceFactory: { source }, scheduler: scheduler, save: { saved.talks.append($0) }), saved)
    }

    @Test func savesWheneverAPhraseSettles() async {
        let source = Source()
        let (model, saved) = recording(source)
        await model.start()
        source.hear("buenos días")
        #expect(saved.talks.isEmpty, "not on every guess")
        source.hear("buenos días hermanos", final: true)
        #expect(saved.talks.last?.transcript.map(\.text) == ["buenos días hermanos"])
        source.hear("leamos Juan 3:16")
        model.stop()
        #expect(saved.talks.last?.transcript.map(\.text) == ["buenos días hermanos", "leamos Juan 3:16"])
        #expect(saved.talks.last?.verses.count == 1)
        #expect(Set(saved.talks.map(\.id)).count == 1, "always the same talk")
    }

    @Test func nothingHeardIsNothingSaved() async {
        let (model, saved) = recording(Source())
        await model.start()
        model.stop()
        #expect(model.record == nil)
        #expect(saved.talks.isEmpty)
    }

    @Test func markKeepsTheRestOfTheSentence() async {
        let source = Source()
        let scheduler = ManualScheduler()
        let (model, saved) = recording(source, scheduler: scheduler)
        await model.start()
        source.hear("si uno no descansa", final: true)
        let moment = model.mark()
        #expect(moment?.quote == "si uno no descansa")
        source.hear("se va a sentir agotado", final: true)
        scheduler.runPending()
        #expect(model.moments.map(\.quote) == ["si uno no descansa se va a sentir agotado"])
        model.setNote("para mi asignación", on: model.moments[0].id)
        #expect(saved.talks.last?.moments.first?.note == "para mi asignación")
    }

    @Test func markBeforeListeningDoesNothing() {
        let (model, _) = recording(Source())
        #expect(model.mark() == nil)
        #expect(model.moments.isEmpty)
    }
}
