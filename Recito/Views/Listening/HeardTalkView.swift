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
    @State private var isRenaming = false
    @State private var newTitle = ""
    @State private var confirmsDelete = false

    var body: some View {
        if let talk = store.talk(with: talkID) {
            content(talk)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(_ talk: HeardTalk) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(talk.title)
                        .font(.title.bold())
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(AXID.Heard.title)
                    Text(subtitle(talk))
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink2)
                }
                if !talk.moments.isEmpty { section("Marks") { ForEach(talk.moments, content: momentRow) } }
                if !talk.verses.isEmpty { section("Verses") { verseGrid(talk.verses) } }
                if !talk.transcript.isEmpty { transcript(talk.transcript) }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: LayoutMetrics.maxColumn)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.bg.ignoresSafeArea())
        .accessibilityIdentifier(AXID.Heard.root)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                ShareLink(item: talk.shareText)
                    .accessibilityIdentifier(AXID.Heard.share)
                Menu {
                    Button {
                        newTitle = talk.title
                        isRenaming = true
                    } label: { Label("Rename", systemImage: "pencil") }
                    Button(role: .destructive) { confirmsDelete = true } label: { Label("Delete", systemImage: "trash") }
                } label: { Label("More", systemImage: "ellipsis.circle") }
                    .accessibilityIdentifier(AXID.Heard.more)
            }
        }
        .sheet(item: $openVerse) { verse in
            PassagePane(verse: verse, onClose: { openVerse = nil })
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $editing) { moment in
            NoteSheet(moment: moment) { save(note: $0, on: moment.id) }
        }
        .alert("Rename", isPresented: $isRenaming) {
            TextField("Title", text: $newTitle)
            Button("Cancel", role: .cancel) {}
            Button("Save") { rename() }
        }
        .confirmationDialog("Delete “\(talk.title)”?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { store.delete(talkID) }
        } message: {
            Text("Its verses, marks and transcript will be gone for good.")
        }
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
                        .padding(.horizontal, Spacing.md)
                        .frame(maxWidth: .infinity, minHeight: Spacing.hitTarget)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
                }
                .buttonStyle(.plain)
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

    private func rename() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, var talk = store.talk(with: talkID) else { return }
        talk.title = title
        store.save(talk)
    }
}
