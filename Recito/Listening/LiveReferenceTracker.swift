//
//  LiveReferenceTracker.swift
//  Recito
//
//  Combines settled speech with the phrase still being recognized, so a verse
//  shows up within a few words and is corrected if the recognizer changes its
//  mind. Pure logic; the view model supplies the clock.
//

import Foundation

nonisolated struct LiveReferenceTracker {
    /// Words that must follow a reference before it shows mid-sentence. Fewer is
    /// faster, but flashes half-heard numbers ("versículo 1" before "13").
    static let liveHoldback = 3

    private var settled = SpokenReferenceDetector()
    private var confirmed: [SpokenReference] = []
    private var provisional: [SpokenReference] = []
    private var phrase = ""
    private var phraseTime: TimeInterval = 0

    /// Everything heard so far, oldest first.
    var references: [SpokenReference] { confirmed + provisional }

    mutating func receive(_ update: TranscriptUpdate, at time: TimeInterval) {
        phraseTime = time
        if update.isFinal {
            confirmed += settled.add(update.text, at: time)
            phrase = ""
        } else {
            phrase = update.text
        }
        let everything = probe(holdback: 0)
        let safe = probe(holdback: Self.liveHoldback)
        let showing = provisional
        // Once shown, a reference stays while the text still supports it.
        provisional = everything.filter { ref in
            safe.contains { $0.isSamePassage(as: ref) } || showing.contains { $0.isSamePassage(as: ref) }
        }
    }

    /// A passage was fixed by hand: later verse numbers follow the right one.
    mutating func moveContext(from: (book: Int, chapter: Int), to: (book: Int, chapter: Int)) {
        settled.moveContext(from: from, to: to, at: phraseTime)
    }

    /// The speaker paused ("Mateo 22:39." ... pages turning): stop waiting.
    mutating func settle() {
        provisional = probe(holdback: 0)
    }

    /// Listening stopped: whatever was heard is final.
    mutating func finish() {
        confirmed += settled.add(phrase, at: phraseTime, holdback: 0)
        phrase = ""
        provisional = []
    }

    private func probe(holdback: Int) -> [SpokenReference] {
        var trial = settled
        return trial.add(phrase, at: phraseTime, holdback: holdback)
    }
}
