//
//  HeardTalkStore.swift
//  Recito
//
//  Heard talks on disk, one JSON file each: a talk is saved again every few
//  seconds while listening, and transcripts are much bigger than scripts, so
//  rewriting one shared file each time would be wasteful.
//

import Combine
import Foundation
import os

final class HeardTalkStore: ObservableObject {
    /// Newest first.
    @Published private(set) var talks: [HeardTalk] = []

    private let directory: URL
    private static let queue = DispatchQueue(label: "com.moisesvargas.Recito.heardstore.write")
    private static let log = Logger(subsystem: "com.moisesvargas.Recito", category: "heardStore")

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("heard", isDirectory: true)
    }

    init(directory: URL = HeardTalkStore.defaultDirectory) {
        self.directory = directory
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            talks = files.filter { $0.pathExtension == "json" }.compactMap { Self.load($0) }.sorted { $0.startedAt > $1.startedAt }
        } catch {
            Self.log.error("Could not read heard talks: \(error.localizedDescription, privacy: .public)")
        }
    }

    func talk(with id: HeardTalk.ID) -> HeardTalk? { talks.first { $0.id == id } }

    /// Adds the talk, or replaces the saved copy.
    func save(_ talk: HeardTalk) {
        if let index = talks.firstIndex(where: { $0.id == talk.id }) {
            guard talks[index] != talk else { return }
            talks[index] = talk
        } else {
            talks.append(talk)
            talks.sort { $0.startedAt > $1.startedAt }
        }
        let url = file(for: talk.id), log = Self.log
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(talk)
            Self.queue.async {
                do { try data.write(to: url, options: .atomic) } catch {
                    log.error("Could not save a heard talk: \(error.localizedDescription, privacy: .public)")
                }
            }
        } catch {
            log.error("Could not encode a heard talk: \(error.localizedDescription, privacy: .public)")
        }
    }

    func delete(_ id: HeardTalk.ID) {
        talks.removeAll { $0.id == id }
        let url = file(for: id)
        Self.queue.async { try? FileManager.default.removeItem(at: url) }
    }

    /// Waits for queued writes (tests).
    func flush() { Self.queue.sync {} }

    private func file(for id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString).json") }

    /// An unreadable file is skipped but left on disk, never overwritten.
    private static func load(_ url: URL) -> HeardTalk? {
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(HeardTalk.self, from: Data(contentsOf: url))
        } catch {
            log.error("Skipped an unreadable heard talk: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
