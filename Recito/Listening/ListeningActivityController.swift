//
//  ListeningActivityController.swift
//  Recito
//
//  Shows Listening mode on the Lock Screen, in the Dynamic Island and in
//  StandBy. Purely a display: listening carries on if it's turned off.
//

import ActivityKit
import Foundation
import os

@MainActor
final class ListeningActivityController {
    static let shared = ListeningActivityController()

    /// ActivityKit allows 4 KB per update; this leaves room for the rest.
    nonisolated static let maxPassageBytes = 2400

    private nonisolated static let log = Logger(subsystem: "com.moisesvargas.Recito", category: "liveActivity")

    private var current: Any?
    /// Stops when the activity does; typed `Any` for the same reason as `current`.
    private var sender: Any?

    /// `nil` takes it down.
    func show(_ status: ListeningStatus?, bible: BibleLibrary) {
        guard #available(iOS 16.1, *) else { return }
        guard let status else { return end() }
        let state = Self.state(for: status, passage: status.verse.flatMap { bible.passage(for: $0.citation) })
        if (current as? Activity<ListeningActivityAttributes>)?.activityState == .active {
            (sender as? LatestValueSender<ListeningActivityAttributes.ContentState>)?.send(state)
        } else if status.isListening {
            // Refused when the person turned Live Activities off; nothing to do.
            do {
                let activity = try Activity.request(
                    attributes: ListeningActivityAttributes(startedAt: status.startedAt), contentState: state
                )
                current = activity
                sender = Self.sender(for: activity)
            } catch {
                Self.log.notice("Not started: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Takes down anything left by a launch that ended without finishing.
    func removeLeftovers() {
        guard #available(iOS 16.1, *) else { return }
        for activity in Activity<ListeningActivityAttributes>.activities {
            Task { await activity.end(dismissalPolicy: .immediate) }
        }
    }

    @available(iOS 16.1, *)
    private func end() {
        guard let activity = current as? Activity<ListeningActivityAttributes> else { return }
        (sender as? LatestValueSender<ListeningActivityAttributes.ContentState>)?.cancel()
        sender = nil
        current = nil
        Task { await activity.end(dismissalPolicy: .immediate) }
    }

    /// iOS can refuse an update from the background without saying so, so each
    /// one is checked and sent again until it shows.
    @available(iOS 16.1, *)
    private static func sender(
        for activity: Activity<ListeningActivityAttributes>
    ) -> LatestValueSender<ListeningActivityAttributes.ContentState> {
        LatestValueSender(
            deliver: { await activity.update(using: $0) },
            // Dismissed by the person: nothing left to deliver to.
            isDelivered: { activity.activityState != .active || activity.contentState == $0 },
            onRetry: { log.notice("Update not showing; retry \($0, privacy: .public)") }
        )
    }

    @available(iOS 16.1, *)
    static func state(for status: ListeningStatus, passage: [BibleVerse]?) -> ListeningActivityAttributes.ContentState {
        .init(
            isListening: status.isListening,
            reference: status.verse?.citation.displayShort,
            passage: passage.map(text),
            markCount: status.markCount
        )
    }

    /// Verse numbers only when there's more than one, cut at a word if long.
    private static func text(_ verses: [BibleVerse]) -> String {
        let full = verses
            .map { verses.count > 1 ? "\($0.number) \($0.text)" : $0.text }
            .joined(separator: " ")
            .replacingOccurrences(of: "\n", with: " ")
        guard full.utf8.count > maxPassageBytes else { return full }
        var cut = full
        while cut.utf8.count > maxPassageBytes { cut.removeLast() }
        if let space = cut.lastIndex(of: " ") { cut = String(cut[..<space]) }
        return cut + "…"
    }
}
