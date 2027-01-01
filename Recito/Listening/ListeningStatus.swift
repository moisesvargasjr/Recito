//
//  ListeningStatus.swift
//  Recito
//
//  Listening mode at a glance, for showing outside the app.
//

import Foundation

struct ListeningStatus: Equatable {
    let isListening: Bool
    let startedAt: Date
    /// The open verse, or the newest one.
    let verse: HeardVerse?
    let markCount: Int
}
