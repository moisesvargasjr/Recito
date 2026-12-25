//
//  ListeningViewModel.swift
//  Recito
//
//  Listening mode: hear a talk, show its scriptures as they're mentioned. The
//  newest verse opens by itself; nothing needs a tap once it's running.
//

import Combine
import Foundation

final class ListeningViewModel: ObservableObject {
    enum Phase: Equatable { case idle, starting, listening, stopped }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var verses: [HeardVerse] = []
    @Published private(set) var selectedID: String?
    /// The last few words heard, as proof the app is following.
    @Published private(set) var caption = ""
    @Published private(set) var notice: String?

    /// Spanish talks only for now; the detector knows Spanish references.
    static let localeIdentifier = "es-US"
    /// Silence after which a trailing reference shows without more words.
    static let pauseDelay: TimeInterval = 1.2
    private static let captionWords = 14

    private let sourceFactory: () -> SpeechSource
    private let scheduler: ReaderScheduler
    private let linker: ScriptureLinker
    private let now: () -> Date

    private var tracker = LiveReferenceTracker()
    private var source: TranscriptReporting?
    private var firstStart: Date?
    private var recentWords: [String] = []
    private var pauseTimer: Cancellable?
    /// Bumped by start and stop, so a start that finishes late is ignored.
    private var session = 0

    init(
        sourceFactory: @escaping () -> SpeechSource,
        scheduler: ReaderScheduler = MainQueueScheduler(),
        linker: ScriptureLinker = JWLibraryLinker(),
        now: @escaping () -> Date = Date.init
    ) {
        self.sourceFactory = sourceFactory
        self.scheduler = scheduler
        self.linker = linker
        self.now = now
    }

    var selected: HeardVerse? { verses.first { $0.id == selectedID } }
    var isActive: Bool { phase == .starting || phase == .listening }

    /// Plain-text list for the share sheet.
    var shareText: String {
        verses.map { verse in
            [verse.citation.displayShort, verse.url?.absoluteString].compactMap { $0 }.joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    // MARK: - Session

    func start() async {
        guard !isActive else { return }
        session += 1
        let current = session
        notice = nil
        guard let source = sourceFactory() as? TranscriptReporting, source.isAvailable else {
            notice = "Speech recognition isn't available on this device."
            return
        }
        phase = .starting
        guard await source.requestAuthorization() else {
            guard current == session else { return }
            fail("Allow Microphone and Speech Recognition for Recito in Settings, then try again.")
            return
        }
        guard current == session else { return }
        self.source = source
        if firstStart == nil { firstStart = now() }
        source.onTranscript = { [weak self] update in
            guard let self, current == self.session else { return }
            self.receive(update)
        }
        do {
            try await source.start(
                localeIdentifier: Self.localeIdentifier,
                onWord: { _ in },
                onLevel: { _ in },
                onStatus: { [weak self] status in
                    // Model download progress; irrelevant once words arrive.
                    guard let self, current == self.session, self.phase == .starting else { return }
                    self.notice = status
                },
                onError: { [weak self] message in
                    guard let self, current == self.session else { return }
                    self.notice = message
                }
            )
            guard current == session else {
                source.stop()
                return
            }
            phase = .listening
            notice = nil
        } catch {
            guard current == session else { return }
            fail("Couldn't start listening: \(error.localizedDescription)")
        }
    }

    func stop() {
        guard isActive else { return }
        endSource()
        tracker.finish()
        refresh()
        phase = .stopped
    }

    /// A phone call or Siri took the microphone.
    func interrupted() {
        guard isActive else { return }
        stop()
        notice = "Listening was interrupted. Tap Listen to continue."
    }

    private func fail(_ message: String) {
        endSource()
        phase = verses.isEmpty ? .idle : .stopped
        notice = message
    }

    private func endSource() {
        session += 1
        pauseTimer?.cancel()
        pauseTimer = nil
        source?.onTranscript = nil
        source?.stop()
        source = nil
    }

    // MARK: - Verses

    /// Tapping a verse opens it; tapping the open one closes it.
    func toggle(_ id: String) { selectedID = selectedID == id ? nil : id }

    /// Close the open verse; the next one heard opens again.
    func closeVerse() { selectedID = nil }

    private func receive(_ update: TranscriptUpdate) {
        notice = nil
        tracker.receive(update, at: firstStart.map { now().timeIntervalSince($0) } ?? 0)
        updateCaption(update)
        refresh()
        pauseTimer?.cancel()
        pauseTimer = scheduler.schedule(after: Self.pauseDelay) { [weak self] in
            guard let self else { return }
            self.tracker.settle()
            self.refresh()
        }
    }

    private func refresh() {
        let known = Set(verses.map(\.id))
        // Keep each card's original time while its phrase is being refined.
        let heardAt = Dictionary(uniqueKeysWithValues: verses.map { ($0.id, $0.heardAt) })
        let cards = HeardVerse.cards(from: tracker.references, linker: linker).map { card in
            HeardVerse(id: card.id, citation: card.citation, url: card.url, heardAt: heardAt[card.id] ?? card.heardAt)
        }
        guard cards != verses else { return }
        verses = cards
        if let newest = cards.last(where: { !known.contains($0.id) }) {
            selectedID = newest.id
        } else if selectedID != nil, selected == nil {
            // The recognizer took back the verse that was open.
            selectedID = cards.last?.id
        }
    }

    private func updateCaption(_ update: TranscriptUpdate) {
        let words = recentWords + update.text.split(whereSeparator: \.isWhitespace).map(String.init)
        let tail = Array(words.suffix(Self.captionWords))
        caption = tail.joined(separator: " ")
        if update.isFinal { recentWords = tail }
    }
}
