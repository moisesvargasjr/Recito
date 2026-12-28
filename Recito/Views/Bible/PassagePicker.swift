//
//  PassagePicker.swift
//  Recito
//
//  Pick the right passage when the recognizer got it wrong: likely mix-ups
//  first, then book, chapter and verse, one tap each.
//

import SwiftUI

struct PassagePicker: View {
    let current: ScriptureCitation
    let onPick: (ScriptureCitation) -> Void
    let onRemove: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private typealias Book = (number: Int, name: String, chapters: Int)

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty { suggestions }
                if query.isEmpty {
                    Section {
                        Button("Remove Verse", role: .destructive) {
                            onRemove()
                            dismiss()
                        }
                        .accessibilityIdentifier(AXID.PassagePicker.remove)
                    }
                }
                Section(query.isEmpty ? "All books" : "") {
                    ForEach(books, id: \.number) { book in
                        NavigationLink(book.name) { chapterGrid(book) }
                            .accessibilityIdentifier(AXID.PassagePicker.book(book.number))
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Book")
            .autocorrectionDisabled()
            .navigationTitle("Change Verse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier(AXID.PassagePicker.cancel)
                }
            }
        }
        .accessibilityIdentifier(AXID.PassagePicker.root)
    }

    // MARK: - Books

    private var books: [Book] {
        let wanted = BibleBookCatalog.normalize(query)
        guard !wanted.isEmpty else { return SpokenReferenceDetector.catalog }
        return SpokenReferenceDetector.catalog.filter { BibleBookCatalog.normalize($0.name).contains(wanted) }
    }

    private var currentBook: Book? {
        guard let number = BibleBookCatalog.bookNumber(for: current.bookCanonical) else { return nil }
        return SpokenReferenceDetector.catalog.first { $0.number == number }
    }

    @ViewBuilder private var suggestions: some View {
        if let currentBook {
            Section("Did they say") {
                ForEach(Self.similarBooks(to: current), id: \.number) { book in
                    let citation = citation(book, current.chapter, current.verseStart, through: current.verseEnd)
                    Button(citation.displayShort) { pick(citation) }
                        .accessibilityIdentifier(AXID.PassagePicker.suggestion(book.number))
                }
                NavigationLink("Another verse in \(currentBook.name) \(current.chapter)") {
                    verseGrid(currentBook, current.chapter)
                }
            }
        }
    }

    /// Books told apart only by "primera", "segunda" or "tercera" that have the
    /// chapter: Juan 5 could be 1 Juan 5, but not 2 Juan.
    static func similarBooks(to citation: ScriptureCitation) -> [(number: Int, name: String, chapters: Int)] {
        func plain(_ name: String) -> String { name.trimmingCharacters(in: CharacterSet(charactersIn: "123 ")) }
        guard let number = BibleBookCatalog.bookNumber(for: citation.bookCanonical),
              let current = SpokenReferenceDetector.catalog.first(where: { $0.number == number }) else { return [] }
        return SpokenReferenceDetector.catalog.filter {
            $0.number != number && plain($0.name) == plain(current.name) && $0.chapters >= citation.chapter
        }
    }

    // MARK: - Chapter and verse

    @ViewBuilder private func chapterGrid(_ book: Book) -> some View {
        if book.chapters == 1 {
            verseGrid(book, 1)
        } else {
            grid(1...book.chapters) { chapter in
                NavigationLink { verseGrid(book, chapter) } label: { cell(chapter) }
                    .accessibilityIdentifier(AXID.PassagePicker.chapter(chapter))
            }
            .navigationTitle(book.name)
        }
    }

    private func verseGrid(_ book: Book, _ chapter: Int) -> some View {
        grid(1...(VerseCounts.count(book: book.number, chapter: chapter) ?? 1)) { verse in
            Button { pick(citation(book, chapter, verse)) } label: { cell(verse) }
                .accessibilityIdentifier(AXID.PassagePicker.verse(verse))
        }
        .navigationTitle("\(book.name) \(chapter)")
    }

    private func grid<Cell: View>(_ numbers: ClosedRange<Int>, @ViewBuilder cell: @escaping (Int) -> Cell) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: Spacing.sm)], spacing: Spacing.sm) {
                ForEach(numbers, id: \.self, content: cell)
            }
            .buttonStyle(.plain)
            .padding(Spacing.lg)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func cell(_ number: Int) -> some View {
        Text("\(number)")
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
    }

    private func citation(_ book: Book, _ chapter: Int, _ verse: Int, through end: Int? = nil) -> ScriptureCitation {
        ScriptureCitation(SpokenReference(
            book: book.number, bookName: book.name, chapter: chapter, verseStart: verse, verseEnd: end, time: 0
        ))
    }

    private func pick(_ citation: ScriptureCitation) {
        onPick(citation)
        dismiss()
    }
}
