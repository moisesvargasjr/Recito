//
//  HomeList.swift
//  Recito
//
//  The home screen's scrolling content: the two doors, then everything recent.
//

import SwiftUI

/// What home can do; kept together so the views below stay free of stores.
struct HomeActions {
    let listen: () -> Void
    let importTalk: () -> Void
    let open: (Talk) -> Void
    let edit: (Talk) -> Void
    let delete: (Talk) -> Void
    let setHidden: (Bool, Talk) -> Void
    let openHeard: (HeardTalk) -> Void
    let deleteHeard: (HeardTalk) -> Void
}

struct HomeList: View {
    @ObservedObject var model: LibraryViewModel
    let talks: [Talk]
    let heard: [HeardTalk]
    let actions: HomeActions

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.uiTestDiagnostics) private var uiTestDiagnostics
    @State private var deleting: HeardTalk?

    var body: some View {
        GeometryReader { proxy in
            FoldReader { snapshot in
                let columns = HomeColumns.make(
                    containerWidth: proxy.size.width,
                    isRegular: horizontalSizeClass == .regular,
                    divisions: snapshot.divisions
                )
                // Standing half folded: doors on the upright half, list below
                // the hinge. While searching, results are all that matters.
                let halves = model.query.isEmpty
                    ? TabletopSplit.compute(size: proxy.size, activeDivisions: snapshot.activeDivisions) : nil
                if let halves {
                    ZStack(alignment: .topLeading) {
                        doors(columns)
                            .padding(.horizontal, LibraryGridPlan.sidePadding)
                            .padding(.vertical, Spacing.md)
                            .placed(in: halves.top)
                        ScrollView { recent(columns).modifier(HomeInsets()) }
                            .placed(in: halves.bottom)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: Spacing.xl) {
                            if model.query.isEmpty { doors(columns) }
                            recent(columns)
                        }
                        .modifier(HomeInsets())
                    }
                }
            }
        }
        .confirmationDialog(
            "Delete “\(deleting?.title ?? "")”?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { talk in
            Button("Delete", role: .destructive) { actions.deleteHeard(talk) }
        } message: { _ in
            Text("Its verses, marks and transcript will be gone for good.")
        }
    }

    private func doors(_ columns: HomeColumns) -> some View {
        let recentID = model.recentTalkID(from: talks)
        return HomeDoors(
            columns: columns,
            continueTalk: talks.first { $0.id == recentID },
            onListen: actions.listen,
            onOpen: actions.open,
            onImport: actions.importTalk,
            onShowMine: { model.filter = .mine }
        )
    }

    private func recent(_ columns: HomeColumns) -> some View {
        let items = model.displayItems(talks: talks, heard: heard)
        let state = LibraryContentState.resolve(
            displayCount: items.count, totalCount: talks.count, searchText: model.searchText, filter: model.filter
        )
        return VStack(spacing: Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.md) {
                    heading
                    Spacer(minLength: Spacing.sm)
                    filterPicker.frame(width: 210)
                }
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    heading
                    filterPicker
                }
            }
            if state == .list {
                LazyVGrid(columns: columns.gridItems, spacing: Spacing.sm) {
                    ForEach(items) { row($0) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AXID.Library.grid)
                .modifier(DiagnosticsValue(enabled: uiTestDiagnostics, value: columns.diagnostics))
            } else {
                LibraryEmptyState(
                    state: state, onImport: actions.importTalk, onShowHidden: { model.showsHidden = true }
                )
            }
        }
    }

    private var heading: some View {
        Text(model.query.isEmpty ? "Recent" : "Results")
            .font(.title3.bold())
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private var filterPicker: some View {
        Picker("Show", selection: $model.filter) {
            ForEach(HomeFilter.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier(AXID.Library.filter)
    }

    @ViewBuilder
    private func row(_ item: HomeItem) -> some View {
        switch item {
        case .mine(let talk):
            let isRecent = talk.id == model.recentTalkID(from: talks)
            let parts = [isRecent ? "Continue" : nil, talk.preferredMode.label, talk.timeLimitLabel, talk.isHidden ? "Hidden" : nil]
            HomeRow(
                title: talk.title, detail: parts.compactMap { $0 }.joined(separator: " · "),
                symbol: "text.alignleft", kind: "Your talk", isAccented: false
            ) { actions.open(talk) }
                .contextMenu { menu(for: talk) }
                .accessibilityIdentifier(AXID.Library.card(talk.id.uuidString))
        case .heard(let talk):
            HomeRow(
                title: talk.title, detail: "\(Self.day(talk.startedAt)) · \(talk.contentsLabel)",
                symbol: "waveform", kind: "Heard", isAccented: true
            ) { actions.openHeard(talk) }
                .contextMenu {
                    Button(role: .destructive) { deleting = talk } label: { Label("Delete", systemImage: "trash") }
                }
                .accessibilityIdentifier(AXID.Library.heard(talk.id.uuidString))
        }
    }

    @ViewBuilder
    private func menu(for talk: Talk) -> some View {
        if talk.source.isVault {
            Button { actions.setHidden(!talk.isHidden, talk) } label: {
                talk.isHidden ? Label("Show", systemImage: "eye") : Label("Hide", systemImage: "eye.slash")
            }
        } else {
            Button { actions.edit(talk) } label: { Label("Edit", systemImage: "pencil") }
            Button(role: .destructive) { actions.delete(talk) } label: { Label("Delete", systemImage: "trash") }
        }
    }

    private static func day(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}

private struct HomeInsets: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, LibraryGridPlan.sidePadding)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xxl)
    }
}

private struct HomeRow: View {
    let title: String
    let detail: String
    let symbol: String
    /// Read by VoiceOver in place of the icon.
    let kind: String
    let isAccented: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                Image(systemName: symbol)
                    .font(.headline)
                    .foregroundStyle(isAccented ? Theme.accent : Theme.ink)
                    .frame(width: 36, height: 36)
                    .background(
                        isAccented ? Theme.accentSoft(scheme) : Theme.surface2,
                        in: RoundedRectangle(cornerRadius: Radius.outlineRow)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
            .contentShape(RoundedRectangle(cornerRadius: Radius.group))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(kind), \(detail)")
        .accessibilityAddTraits(.isButton)
    }
}

/// Exposes `value` as the accessibility value only under UI tests.
private struct DiagnosticsValue: ViewModifier {
    let enabled: Bool
    let value: String

    func body(content: Content) -> some View {
        if enabled { content.accessibilityValue(value) } else { content }
    }
}
