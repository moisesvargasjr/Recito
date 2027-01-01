//
//  LibraryViewModel.swift
//  Recito
//
//  Search, filter and order for the home list, which mixes the talks you give
//  with the talks you've heard. Most recent first; the last-opened talk of
//  yours carries "Continue".
//

import Foundation
import Combine

enum HomeFilter: String, CaseIterable, Identifiable {
    case all, heard, mine
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

enum HomeItem: Identifiable, Equatable {
    case mine(Talk)
    case heard(HeardTalk)

    var id: UUID {
        switch self {
        case .mine(let talk): return talk.id
        case .heard(let talk): return talk.id
        }
    }

    var date: Date {
        switch self {
        case .mine(let talk): return talk.lastOpenedAt
        case .heard(let talk): return talk.startedAt
        }
    }
}

final class LibraryViewModel: ObservableObject {
    @Published var searchText: String = ""
    @Published var filter: HomeFilter = .all

    /// Whether hidden talks are shown (so they can be un-hidden again).
    @Published var showsHidden: Bool = false

    var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    func displayItems(talks: [Talk], heard: [HeardTalk]) -> [HomeItem] {
        let mine = filter == .heard ? [] : displayTalks(from: talks).map(HomeItem.mine)
        let listened = filter == .mine ? [] : heard
            .filter { query.isEmpty || $0.matches(query) }
            .map(HomeItem.heard)
        return (mine + listened).sorted { $0.date > $1.date }
    }

    /// Talks sorted most-recent-first, filtered by the search text.
    func displayTalks(from talks: [Talk]) -> [Talk] {
        let visible = showsHidden ? talks : talks.filter { !$0.isHidden }
        let sorted = visible.sorted { $0.lastOpenedAt > $1.lastOpenedAt }
        guard !query.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.sourceText.localizedCaseInsensitiveContains(query)
        }
    }

    /// The talk that should show the "Continue" badge (the most recent), if any.
    func recentTalkID(from talks: [Talk]) -> Talk.ID? {
        talks.filter { !$0.isHidden }.max(by: { $0.lastOpenedAt < $1.lastOpenedAt })?.id
    }

    func hiddenCount(in talks: [Talk]) -> Int {
        talks.filter(\.isHidden).count
    }
}
