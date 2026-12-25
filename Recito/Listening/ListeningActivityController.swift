//
//  ListeningActivityController.swift
//  Recito
//
//  Shows Listening mode on the Lock Screen, in the Dynamic Island and in
//  StandBy. Purely a display: listening carries on if it's turned off.
//

import ActivityKit
import Foundation

@MainActor
final class ListeningActivityController {
    static let shared = ListeningActivityController()

    /// ActivityKit allows 4 KB per update; this leaves room for the rest.
    nonisolated static let maxPassageBytes = 2400

    /// Updates run one after another so an older verse can't land last.
    private var queue: Task<Void, Never>?
    private var current: Any?

    /// `nil` takes it down.
    func show(_ status: ListeningStatus?, bible: BibleLibrary) {
        guard #available(iOS 16.1, *) else { return }
        guard let status else { return end() }
        let state = Self.state(for: status, passage: status.verse.flatMap { bible.passage(for: $0.citation) })
        if let activity = current as? Activity<ListeningActivityAttributes>, activity.activityState == .active {
            enqueue { await activity.update(using: state) }
        } else if status.isListening {
            // Refused when the person turned Live Activities off; nothing to do.
            current = try? Activity.request(
                attributes: ListeningActivityAttributes(startedAt: status.startedAt), contentState: state
            )
        }
    }

    /// Takes down anything left by a launch that ended without finishing.
    func removeLeftovers() {
        guard #available(iOS 16.1, *) else { return }
        for activity in Activity<ListeningActivityAttributes>.activities {
            enqueue { await activity.end(dismissalPolicy: .immediate) }
        }
    }

    @available(iOS 16.1, *)
    private func end() {
        guard let activity = current as? Activity<ListeningActivityAttributes> else { return }
        current = nil
        enqueue { await activity.end(dismissalPolicy: .immediate) }
    }

    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let previous = queue
        queue = Task {
            await previous?.value
            await work()
        }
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
