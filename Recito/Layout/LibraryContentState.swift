//
//  LibraryContentState.swift
//  Recito
//
//  What the home list shows: its rows, or why there are none. Pure so the
//  choice is unit-tested independently of the view.
//

import Foundation

enum LibraryContentState: Equatable, Sendable {
    case list
    /// Nothing of yours yet (and nothing heard, unless filtered to yours).
    case noTalks
    /// Filtered to heard talks, and there are none.
    case nothingHeard
    /// Every talk is hidden and Show Hidden is off.
    case allHidden
    /// A search is active and nothing matched.
    case noResults(query: String)

    static func resolve(displayCount: Int, totalCount: Int, searchText: String, filter: HomeFilter = .all) -> LibraryContentState {
        guard displayCount == 0 else { return .list }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty { return .noResults(query: query) }
        if filter == .heard { return .nothingHeard }
        return totalCount == 0 ? .noTalks : .allHidden
    }
}
