//
//  ListeningViewModel.swift
//  Recito
//
//  Listening mode: hear a talk, show its scriptures as they're mentioned, and
//  keep a record of it. The newest verse opens by itself; nothing needs a tap
//  once it's running. The record is saved every time a phrase settles, so a
//  crash or a dead battery loses a few seconds, not the talk.
//

import Combine
import Foundation

final class ListeningViewModel: ObservableObject {
    enum Phase: Equatable { case idle, starting, listening, stopped }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var verses: [HeardVerse] = []
    @Published private(set) var moments: [HeardTalk.Moment] = []
    @Published private(set) var selectedID: String?
    /// The last few words heard, as proof the app is following.
    @Published private(set) var caption = ""
    @Published private(set) var notice: String?
    @Published private(set) var startedAt: Date?
    @Published private(set) var transcript: [HeardTalk.Line] = []
    /// The phrase still being recognized.
    @Published private(set) var phrase = ""
    @Published private(set) var details = HeardTalk.Details()

    /// Spanish talks only for now; the detector knows Spanish references.
    static let localeIdentifier = "es-US"
    /// Silence after which a trailing reference shows without more words.
    static let pauseDelay: TimeInterval = 1.2
    /// A tap usually lands mid-sentence; wait this long for the rest of it.
    static let quoteDelay: TimeInterval = 4
    private static let captionWords = 14
    private static let quoteWords = 40

    private let sourceFactory: () -> SpeechSource
    private let scheduler: ReaderScheduler
    private let linker: ScriptureLinker
    private let now: () -> Date
    private let save: (HeardTalk) -> Void
    /// Told what to show outside the app; nil once the talk is closed.
    private let onStatus: (ListeningStatus?) -> Void
    private var lastStatus: ListeningStatus?

    private let talkID = UUID()
    private var tracker = LiveReferenceTracker()
    private var source: TranscriptReporting?
    /// When the current phrase began.
    private var phraseStart: TimeInterval?
    /// Tail of the settled words, enough for a quote.
    private var recentWords: [String] = []
    /// Verses fixed by hand, by card. The recognizer no longer has a say in them.
    private var fixed: [String: HeardVerse] = [:]
    /// Cards removed by hand; the recognizer can't bring them back.
    private var removed: Set<String> = []
    private var pauseTimer: Cancellable?
    private var quoteTimers: [UUID: Cancellable] = [:]
    /// Bumped by start and stop, so a start that finishes late is ignored.
    private var session = 0

    init(
        sourceFactory: @escaping () -> SpeechSource,
        scheduler: ReaderScheduler = MainQueueScheduler(),
        linker: ScriptureLinker = JWLibraryLinker(),
        now: @escaping () -> Date = Date.init,
        save: @escaping (HeardTalk) -> Void = { _ in },
        onStatus: @escaping (ListeningStatus?) -> Void = { _ in }
    ) {
        self.sourceFactory = sourceFactory
        self.scheduler = scheduler
        self.linker = linker
        self.now = now
        self.save = save
        self.onStatus = onStatus
    }

    var selected: HeardVerse? { verses.first { $0.id == selectedID } }
    var isActive: Bool { phase == .starting || phase == .listening }

    /// The talk so far; nil until there is something worth keeping.
    var record: HeardTalk? {
        guard let startedAt else { return nil }
        let talk = HeardTalk(
            id: talkID,
            title: HeardTalk.defaultTitle(for: startedAt),
            startedAt: startedAt,
            duration: max(transcript.last?.time ?? 0, moments.last?.time ?? 0, lastHeard),
            verses: verses,
            moments: moments,
            transcript: transcript
        ).with(details)
        return talk.isEmpty ? nil : talk
    }

    private var lastHeard: TimeInterval = 0
    private var elapsed: TimeInterval { startedAt.map { now().timeIntervalSince($0) } ?? 0 }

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
            if startedAt == nil { startedAt = now() }
            phase = .listening
            notice = nil
            reportStatus()
        } catch {
            guard current == session else { return }
            fail("Couldn't start listening: \(error.localizedDescription)")
        }
    }

    func stop() {
        guard isActive else { return }
        endSource()
        settlePhrase()
        tracker.finish()
        refresh()
        phase = .stopped
        saveRecord()
        reportStatus()
    }

    /// The screen is going away.
    func close() {
        stop()
        guard lastStatus != nil else { return }
        lastStatus = nil
        onStatus(nil)
    }

    private func reportStatus() {
        // The Live Activity can only start once listening really has.
        guard let startedAt, phase == .listening || phase == .stopped else { return }
        let status = ListeningStatus(
            isListening: phase == .listening, startedAt: startedAt, verse: selected ?? verses.last,
            markCount: moments.count
        )
        guard status != lastStatus else { return }
        lastStatus = status
        onStatus(status)
    }

    /// A phone call or Siri took the microphone.
    func interrupted() {
        guard isActive else { return }
        stop()
        notice = "Listening was interrupted. Tap Keep Listening to continue."
    }

    private func fail(_ message: String) {
        endSource()
        phase = startedAt == nil ? .idle : .stopped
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

    // MARK: - Marks

    /// Bookmark what is being said right now.
    @discardableResult
    func mark() -> HeardTalk.Moment? {
        guard startedAt != nil else { return nil }
        let moment = HeardTalk.Moment(id: UUID(), time: elapsed, quote: lastWords(Self.quoteWords), note: "")
        moments.append(moment)
        saveRecord()
        reportStatus()
        quoteTimers[moment.id] = scheduler.schedule(after: Self.quoteDelay) { [weak self] in
            guard let self, let index = self.moments.firstIndex(where: { $0.id == moment.id }) else { return }
            self.moments[index].quote = self.lastWords(Self.quoteWords)
            self.quoteTimers[moment.id] = nil
            self.saveRecord()
        }
        return moment
    }

    func setNote(_ note: String, on id: UUID) {
        guard let index = moments.firstIndex(where: { $0.id == id }) else { return }
        moments[index].note = note
        saveRecord()
    }

    // MARK: - Verses

    /// Tapping a verse opens it; tapping the open one closes it.
    func toggle(_ id: String) {
        selectedID = selectedID == id ? nil : id
        reportStatus()
    }

    /// The recognizer got it wrong; show this passage instead.
    func fix(_ id: String, to citation: ScriptureCitation) {
        guard let index = verses.firstIndex(where: { $0.id == id }) else { return }
        let wrong = verses[index].citation
        let right = verses[index].moved(to: citation, linker: linker)
        fixed[id] = right
        verses[index] = right
        if let from = BibleBookCatalog.bookNumber(for: wrong.bookCanonical),
           let to = BibleBookCatalog.bookNumber(for: citation.bookCanonical) {
            tracker.moveContext(from: (from, wrong.chapter), to: (to, citation.chapter))
        }
        saveRecord()
        reportStatus()
    }

    /// It was never said, or isn't worth keeping.
    func remove(_ id: String) {
        guard verses.contains(where: { $0.id == id }) else { return }
        removed.insert(id)
        fixed[id] = nil
        verses.removeAll { $0.id == id }
        if selectedID == id { selectedID = nil }
        saveRecord()
        reportStatus()
    }

    func setDetails(_ details: HeardTalk.Details) {
        self.details = details
        saveRecord()
    }

    /// Close the open verse; the next one heard opens again.
    func closeVerse() { selectedID = nil }

    private func receive(_ update: TranscriptUpdate) {
        // Words can beat `start` returning.
        if startedAt == nil { startedAt = now() }
        notice = nil
        lastHeard = elapsed
        tracker.receive(update, at: elapsed)
        phrase = update.text
        if phraseStart == nil { phraseStart = elapsed }
        caption = lastWords(Self.captionWords)
        if update.isFinal { settlePhrase() }
        refresh()
        if update.isFinal { saveRecord() }
        pauseTimer?.cancel()
        pauseTimer = scheduler.schedule(after: Self.pauseDelay) { [weak self] in
            guard let self else { return }
            self.tracker.settle()
            self.refresh()
        }
    }

    /// Moves the current phrase into the transcript.
    private func settlePhrase() {
        var text = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        // The recognizer often puts a sentence's "." at the start of the next phrase.
        let stray = text.prefix { ".,;:".contains($0) }
        if !stray.isEmpty {
            text = text.dropFirst(stray.count).trimmingCharacters(in: .whitespaces)
            if let last = transcript.popLast() {
                transcript.append(HeardTalk.Line(time: last.time, text: last.text + stray))
            }
        }
        if !text.isEmpty { transcript.append(HeardTalk.Line(time: phraseStart ?? elapsed, text: text)) }
        recentWords = words(limit: Self.quoteWords)
        phrase = ""
        phraseStart = nil
    }

    private func words(limit: Int) -> [String] {
        Array((recentWords + phrase.split(whereSeparator: \.isWhitespace).map(String.init)).suffix(limit))
    }

    private func lastWords(_ count: Int) -> String { words(limit: count).joined(separator: " ") }

    private func saveRecord() {
        if let record { save(record) }
    }

    private func refresh() {
        let known = Set(verses.map(\.id))
        // Keep each card's original time while its phrase is being refined.
        let heardAt = Dictionary(uniqueKeysWithValues: verses.map { ($0.id, $0.heardAt) })
        let heard = HeardVerse.cards(from: tracker.references, linker: linker).filter { !removed.contains($0.id) }.map { card in
            fixed[card.id]
                ?? HeardVerse(id: card.id, citation: card.citation, url: card.url, heardAt: heardAt[card.id] ?? card.heardAt)
        }
        // A fixed verse stays even if the recognizer takes the original back.
        let heardIDs = Set(heard.map(\.id))
        let kept = fixed.values.filter { !heardIDs.contains($0.id) }
        let cards = kept.isEmpty ? heard : (heard + kept).sorted { $0.heardAt < $1.heardAt }
        guard cards != verses else { return }
        verses = cards
        if let newest = cards.last(where: { !known.contains($0.id) }) {
            selectedID = newest.id
        } else if selectedID != nil, selected == nil {
            // The recognizer took back the verse that was open.
            selectedID = cards.last?.id
        }
        reportStatus()
    }
}
