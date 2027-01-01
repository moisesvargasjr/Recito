//
//  HeardTalkView.swift
//  Recito
//
//  A saved talk: your marks first, then verses, then the transcript.
//

import SwiftUI

struct HeardTalkView: View {
    let talkID: HeardTalk.ID

    @EnvironmentObject private var store: HeardTalkStore
    @Environment(\.dismiss) private var dismiss
    @State private var openVerse: HeardVerse?
    @State private var editing: HeardTalk.Moment?
    @State private var editsDetails = false
    @State private var confirmsDelete = false

    var body: some View {
        if let talk = store.talk(with: talkID) {
            content(talk)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(_ talk: HeardTalk) -> some View {
        FoldSizeReader { size, fold in
            let hasNotes = !talk.moments.isEmpty || !talk.verses.isEmpty
            let plan = hasNotes && !talk.transcript.isEmpty
                ? TwoPanePlan.resolve(size: size, divisions: fold.divisions, activeDivisions: fold.activeDivisions)
                : nil
            if let plan {
                ZStack(alignment: .topLeading) {
                    // Standing folded, the half you tap is the flat one.
                    column {
                        notes(talk)
                        if !plan.isStacked { verses(talk) }
                    }
                    .placed(in: plan.first)
                    column {
                        if plan.isStacked { verses(talk) }
                        transcript(talk.transcript)
                    }
                    .placed(in: plan.second)
                }
            } else {
                column {
                    notes(talk)
                    verses(talk)
                    if !talk.transcript.isEmpty { transcript(talk.transcript) }
                }
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .accessibilityIdentifier(AXID.Heard.root)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ShareLink(item: talk.shareText)
                    .accessibilityIdentifier(AXID.Heard.share)
                Menu {
                    Button { editsDetails = true } label: { Label("Edit Details", systemImage: "pencil") }
                        .accessibilityIdentifier(AXID.Heard.editDetails)
                    Button(role: .destructive) { confirmsDelete = true } label: { Label("Delete", systemImage: "trash") }
                } label: { Label("More", systemImage: "ellipsis.circle") }
                    .accessibilityIdentifier(AXID.Heard.more)
            }
        }
        .sheet(item: $openVerse) { verse in
            PassagePane(
                citation: verse.citation, url: verse.url, showsChapter: true,
                onFix: { fix(verse, to: $0) }, onRemove: { remove(verse) }, onClose: { openVerse = nil }
            )
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $editing) { moment in
            NoteSheet(moment: moment) { save(note: $0, on: moment.id) }
        }
        .sheet(isPresented: $editsDetails) {
            TalkDetailsSheet(details: talk.details, defaultTitle: talk.title) { details in
                if let talk = store.talk(with: talkID) { store.save(talk.with(details)) }
            }
        }
        .confirmationDialog("Delete “\(talk.title)”?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { store.delete(talkID) }
        } message: {
            Text("Its verses, marks and transcript will be gone for good.")
        }
    }

    private func column<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl, content: content)
                .padding(Spacing.lg)
                .frame(maxWidth: LayoutMetrics.maxColumn)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func notes(_ talk: HeardTalk) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(talk.title)
                .font(.title.bold())
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(AXID.Heard.title)
            if let byline = talk.byline {
                Text(byline).font(.headline).foregroundStyle(Theme.ink2)
            }
            Text(subtitle(talk))
                .font(.subheadline)
                .foregroundStyle(Theme.ink2)
            if let notes = talk.notes {
                Text(notes).font(.body).foregroundStyle(Theme.ink).padding(.top, Spacing.sm)
            }
        }
        if !talk.moments.isEmpty { section("Marks") { ForEach(talk.moments, content: momentRow) } }
    }

    @ViewBuilder
    private func verses(_ talk: HeardTalk) -> some View {
        if !talk.verses.isEmpty { section("Verses") { verseGrid(talk.verses) } }
    }

    private func subtitle(_ talk: HeardTalk) -> String {
        let date = talk.startedAt.formatted(date: .abbreviated, time: .shortened)
        return "\(date) · \(max(1, Int((talk.duration / 60).rounded()))) min"
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func momentRow(_ moment: HeardTalk.Moment) -> some View {
        Button { editing = moment } label: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if !moment.note.isEmpty {
                    Text(moment.note).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                }
                if !moment.quote.isEmpty {
                    Text("“\(moment.quote)”").font(.body).foregroundStyle(moment.note.isEmpty ? Theme.ink : Theme.ink2)
                }
                Text(TimeFormat.elapsed(moment.time) + (moment.note.isEmpty ? " · Add a note" : ""))
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink2)
            }
            .multilineTextAlignment(.leading)
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Edits the note")
        .accessibilityIdentifier(AXID.Heard.moment)
    }

    private func verseGrid(_ verses: [HeardVerse]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Spacing.sm)], spacing: Spacing.sm) {
            ForEach(verses) { verse in
                Button { openVerse = verse } label: {
                    Text(verse.citation.displayShort)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, Spacing.sm)
                        .frame(maxWidth: .infinity, minHeight: Spacing.hitTarget)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) { remove(verse) } label: { Label("Remove Verse", systemImage: "trash") }
                }
                .accessibilityIdentifier(AXID.Heard.verse(verse.id))
            }
        }
    }

    private func transcript(_ lines: [HeardTalk.Line]) -> some View {
        section("Transcript") {
            LazyVStack(alignment: .leading, spacing: Spacing.md) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TimeFormat.elapsed(line.time))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Theme.ink2)
                        Text(line.text)
                            .font(.body)
                            .foregroundStyle(Theme.ink)
                            .textSelection(.enabled)
                    }
                }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AXID.Heard.transcript)
            Text("Written by speech recognition, so expect mistakes.")
                .font(.footnote)
                .foregroundStyle(Theme.ink2)
        }
    }

    // MARK: - Changes

    private func save(note: String, on id: UUID) {
        guard var talk = store.talk(with: talkID), let index = talk.moments.firstIndex(where: { $0.id == id }) else { return }
        talk.moments[index].note = note
        store.save(talk)
    }

    private func remove(_ verse: HeardVerse) {
        guard var talk = store.talk(with: talkID) else { return }
        talk.verses.removeAll { $0.id == verse.id }
        openVerse = nil
        store.save(talk)
    }

    private func fix(_ verse: HeardVerse, to citation: ScriptureCitation) {
        guard var talk = store.talk(with: talkID), let index = talk.verses.firstIndex(where: { $0.id == verse.id }) else { return }
        talk.verses[index] = verse.moved(to: citation)
        store.save(talk)
        openVerse = talk.verses[index]
    }
}
