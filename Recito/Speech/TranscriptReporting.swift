//
//  TranscriptReporting.swift
//  Recito
//
//  Whole-phrase transcript updates, beside SpeechSource's word stream. Voice-
//  follow wants words as early as possible and never revises them; Listening
//  mode needs the recognizer's corrections too, so it reads phrases instead.
//

import Foundation

/// The current phrase. Each update replaces the previous one until `isFinal`,
/// after which the next update starts a new phrase.
nonisolated struct TranscriptUpdate: Equatable, Sendable {
    let text: String
    let isFinal: Bool
}

protocol TranscriptReporting: SpeechSource {
    /// Set before `start`. Called on the main thread.
    var onTranscript: ((TranscriptUpdate) -> Void)? { get set }
}
