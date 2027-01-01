//
//  ListeningActivityTests.swift
//  RecitoTests
//

import Foundation
import Testing
@testable import Recito

@MainActor
struct ListeningActivityTests {
    @MainActor
    private final class Source: TranscriptReporting {
        var onTranscript: ((TranscriptUpdate) -> Void)?
        var isAvailable = true
        func requestAuthorization() async -> Bool { true }
        func start(
            localeIdentifier: String,
            onWord: @escaping (RecognizedWord) -> Void,
            onLevel: @escaping (Float) -> Void,
            onStatus: @escaping (String) -> Void,
            onError: @escaping (String) -> Void
        ) async throws {}
        func stop() {}
    }

    @Test func reportsEachChangeOnceAndThenTheEnd() async {
        let source = Source()
        var reports: [ListeningStatus?] = []
        let model = ListeningViewModel(sourceFactory: { source }, onStatus: { reports.append($0) })
        await model.start()
        source.onTranscript?(TranscriptUpdate(text: "Juan 3:16 dice lo siguiente hermanos", isFinal: false))
        source.onTranscript?(TranscriptUpdate(text: "Juan 3:16 dice lo siguiente hermanos", isFinal: true))
        model.mark()
        model.interrupted()
        model.close()
        model.close()
        #expect(reports.map { $0?.verse?.citation.displayShort } == [nil, "Juan 3:16", "Juan 3:16", "Juan 3:16", nil])
        #expect(reports.map { $0?.markCount } == [0, 0, 1, 1, nil])
        #expect(reports.map { $0?.isListening } == [true, true, true, false, nil])
    }

    private func state(_ passage: [BibleVerse]?) -> ListeningActivityAttributes.ContentState {
        let status = ListeningStatus(isListening: true, startedAt: Date(), verse: nil, markCount: 0)
        return ListeningActivityController.state(for: status, passage: passage)
    }

    @Test func numbersVersesOnlyInARange() {
        #expect(state([BibleVerse(number: 16, text: "Uno.\nDos.")]).passage == "Uno. Dos.")
        #expect(state([BibleVerse(number: 4, text: "Uno."), BibleVerse(number: 5, text: "Dos.")]).passage == "4 Uno. 5 Dos.")
        #expect(state(nil).passage == nil)
    }

    @Test func longPassagesFitTheSystemLimit() throws {
        let long = state([BibleVerse(number: 1, text: String(repeating: "ñandú y pingüino ", count: 600))])
        #expect(try JSONEncoder().encode(long).count < 4096)
        #expect(long.passage?.hasSuffix("…") == true)
    }
}
