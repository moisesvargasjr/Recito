//
//  LibraryEmptyState.swift
//  Recito
//
//  Shown under the Listen and Speak doors when the list has nothing in it.
//

import SwiftUI

struct LibraryEmptyState: View {
    let state: LibraryContentState
    let onImport: () -> Void
    let onShowHidden: () -> Void

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.ink2)
            switch state {
            case .noTalks:
                Button("Import a Talk", action: onImport)
                    .frame(minHeight: Spacing.hitTarget)
                    .accessibilityIdentifier(AXID.Library.emptyStateImport)
            case .allHidden:
                Button("Show Hidden", action: onShowHidden)
                    .frame(minHeight: Spacing.hitTarget)
            case .list, .nothingHeard, .noResults:
                EmptyView()
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 420)
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.xxl)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Library.emptyState)
    }

    private var title: String {
        switch state {
        case .noResults: return "No Results"
        case .allHidden: return "All Talks Hidden"
        case .nothingHeard: return "Nothing Heard Yet"
        case .noTalks, .list: return "No Talks Yet"
        }
    }

    private var message: String {
        switch state {
        case .noResults(let query): return "Nothing matches “\(query)”."
        case .allHidden: return "Every talk of yours is hidden."
        case .nothingHeard: return "Tap Listen at the next talk. Your notes are saved here."
        case .noTalks, .list: return "Paste a script, import a file, or follow a folder of notes."
        }
    }
}
