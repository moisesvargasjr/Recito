//
//  ListeningActivityAttributes.swift
//  RecitoShared
//
//  What Listening mode's Live Activity shows. Compiled into both the app,
//  which fills it in, and the widget extension, which draws it.
//

import ActivityKit
import AppIntents
import Foundation

@available(iOS 16.1, *)
nonisolated struct ListeningActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var isListening: Bool
        /// Nil until the first verse.
        var reference: String?
        /// Nil when the Bible text isn't on this device.
        var passage: String?
        var markCount: Int
    }

    let startedAt: Date
}

/// The Mark button on the Live Activity. iOS runs it inside the app.
@available(iOS 17.0, *)
nonisolated struct MarkMomentIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Mark This Moment"
    static let isDiscoverable = false

    /// Set by the app while it's listening.
    @MainActor static var onMark: (() -> Void)?

    func perform() async throws -> some IntentResult {
        await Self.onMark?()
        return .result()
    }
}
