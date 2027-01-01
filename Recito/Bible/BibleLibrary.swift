//
//  BibleLibrary.swift
//  Recito
//
//  Recito's own copy of the Bible file, for showing verses as plain text without
//  internet. The Bible never ships with the app: each person downloads it from
//  jw.org and picks it here.
//

import Combine
import Foundation

final class BibleLibrary: ObservableObject {
    @Published private(set) var isInstalled = false
    @Published private(set) var isInstalling = false

    private let fileURL: URL
    private var bible: BibleEPUB?
    private var lastChapter: (book: Int, chapter: Int, verses: [BibleVerse])?

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    init(directory: URL = BibleLibrary.defaultDirectory) {
        fileURL = directory.appendingPathComponent("bible-es.epub")
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        bible = try? BibleEPUB(url: fileURL)
        isInstalled = bible != nil
    }

    /// Verses for a citation; nil when there's no Bible or no text for it.
    func passage(for citation: ScriptureCitation) -> [BibleVerse]? {
        let range = citation.verseStart...max(citation.verseStart, citation.verseEnd ?? citation.verseStart)
        let found = chapter(of: citation)?.filter { range.contains($0.number) } ?? []
        return found.isEmpty ? nil : found
    }

    /// The whole chapter the citation is in.
    func chapter(of citation: ScriptureCitation) -> [BibleVerse]? {
        guard let bible, let book = BibleBookCatalog.bookNumber(for: citation.bookCanonical) else { return nil }
        if lastChapter?.book != book || lastChapter?.chapter != citation.chapter {
            lastChapter = (book, citation.chapter, bible.verses(book: book, chapter: citation.chapter))
        }
        return lastChapter?.verses
    }

    /// Checks the picked file and keeps a copy; the original can be deleted.
    func install(from source: URL) async throws {
        isInstalling = true
        defer { isInstalling = false }
        let destination = fileURL
        let installed = try await Task.detached(priority: .userInitiated) {
            try Self.copy(source, to: destination)
        }.value
        lastChapter = nil
        bible = installed
        isInstalled = true
    }

    func remove() throws {
        try FileManager.default.removeItem(at: fileURL)
        bible = nil
        lastChapter = nil
        isInstalled = false
    }

    private nonisolated static func copy(_ source: URL, to destination: URL) throws -> BibleEPUB {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let files = FileManager.default
        try files.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        var staged = destination.deletingLastPathComponent().appendingPathComponent("bible-\(UUID().uuidString).tmp")
        defer { try? files.removeItem(at: staged) }

        // Coordinated, so a file still in iCloud is downloaded first.
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: source, error: &coordinationError) { readable in
            do { try files.copyItem(at: readable, to: staged) } catch { copyError = error }
        }
        if let error = coordinationError ?? copyError { throw error }

        _ = try BibleEPUB(url: staged)
        // It can be downloaded again, so keep it out of the person's backups.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try staged.setResourceValues(values)
        if files.fileExists(atPath: destination.path) {
            _ = try files.replaceItemAt(destination, withItemAt: staged)
        } else {
            try files.moveItem(at: staged, to: destination)
        }
        return try BibleEPUB(url: destination)
    }
}
