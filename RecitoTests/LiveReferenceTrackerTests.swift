//
//  LiveReferenceTrackerTests.swift
//  RecitoTests
//

import Testing
@testable import Recito

struct LiveReferenceTrackerTests {
    private func live(_ text: String) -> TranscriptUpdate { TranscriptUpdate(text: text, isFinal: false) }
    private func final(_ text: String) -> TranscriptUpdate { TranscriptUpdate(text: text, isFinal: true) }
    private func shown(_ tracker: LiveReferenceTracker) -> [String] { tracker.references.map(\.display) }

    @Test func showsBeforeThePhraseIsFinal() {
        var tracker = LiveReferenceTracker()
        tracker.receive(live("vamos a Mateo 22:39"), at: 1)
        #expect(shown(tracker).isEmpty, "waits for a few more words")
        tracker.receive(live("vamos a Mateo 22:39 por favor hermano"), at: 2)
        #expect(shown(tracker) == ["Mateo 22:39"])
    }

    @Test func pauseShowsATrailingReference() {
        var tracker = LiveReferenceTracker()
        tracker.receive(live("vamos a Mateo 22:39"), at: 1)
        tracker.settle()
        #expect(shown(tracker) == ["Mateo 22:39"])
    }

    @Test func staysVisibleWhenSpeechResumesAfterAPause() {
        var tracker = LiveReferenceTracker()
        tracker.receive(live("vamos a Mateo 22:39"), at: 1)
        tracker.settle()
        tracker.receive(live("vamos a Mateo 22:39 dice"), at: 4)
        #expect(shown(tracker) == ["Mateo 22:39"])
        tracker.receive(final("vamos a Mateo 22:39 dice"), at: 5)
        #expect(shown(tracker) == ["Mateo 22:39"])
        tracker.receive(live("ama a tu prójimo como te amas a ti mismo muy bien entonces ahora tenemos esto"), at: 9)
        #expect(shown(tracker) == ["Mateo 22:39"], "never duplicated")
    }

    @Test func correctionReplacesTheEarlierGuess() {
        var tracker = LiveReferenceTracker()
        tracker.receive(live("Mateo capítulo 22 versículo 3"), at: 1)
        tracker.settle()
        #expect(shown(tracker) == ["Mateo 22:3"])
        tracker.receive(final("Mateo capítulo 22 versículo 39"), at: 2)
        tracker.settle()
        #expect(shown(tracker) == ["Mateo 22:39"])
    }

    @Test func finishKeepsWhatWasHeard() {
        var tracker = LiveReferenceTracker()
        tracker.receive(live("Juan 3:16"), at: 1)
        tracker.finish()
        #expect(shown(tracker) == ["Juan 3:16"])
        tracker.settle()
        #expect(shown(tracker) == ["Juan 3:16"])
    }
}
