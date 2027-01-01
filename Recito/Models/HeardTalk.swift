//
//  HeardTalk.swift
//  Recito
//
//  What Listening mode keeps from a talk: verses, marked moments and the
//  transcript. Text only; the audio is never stored.
//

import Foundation

struct HeardTalk: Identifiable, Codable, Equatable {
    struct Line: Codable, Equatable {
        /// Seconds since listening began.
        let time: TimeInterval
        let text: String
    }

    struct Moment: Identifiable, Codable, Equatable {
        let id: UUID
        let time: TimeInterval
        /// What was being said around the tap.
        var quote: String
        var note: String
    }

    /// What the person writes down about the talk. All optional.
    struct Details: Equatable {
        var title = ""
        var speaker = ""
        var congregation = ""
        var notes = ""
    }

    let id: UUID
    var title: String
    let startedAt: Date
    var duration: TimeInterval
    var verses: [HeardVerse]
    var moments: [Moment]
    var transcript: [Line]
    // Optional so talks saved before these existed still open.
    var speaker: String?
    var congregation: String?
    var notes: String?

    var details: Details {
        Details(title: title, speaker: speaker ?? "", congregation: congregation ?? "", notes: notes ?? "")
    }

    /// Blank fields are cleared; a blank title keeps the current one.
    func with(_ details: Details) -> HeardTalk {
        func filled(_ text: String) -> String? {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        var copy = self
        copy.title = filled(details.title) ?? title
        copy.speaker = filled(details.speaker)
        copy.congregation = filled(details.congregation)
        copy.notes = filled(details.notes)
        return copy
    }

    /// "Speaker · Congregation"; nil when neither is known.
    var byline: String? {
        let parts = [speaker, congregation].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var isEmpty: Bool { verses.isEmpty && moments.isEmpty && transcript.isEmpty }

    /// "Sunday morning": recognizable without asking for a title mid-meeting.
    static func defaultTitle(for date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let weekday = date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide)
        )
        switch calendar.component(.hour, from: date) {
        case ..<12: return "\(weekday) morning"
        case ..<17: return "\(weekday) afternoon"
        default: return "\(weekday) evening"
        }
    }

    /// "6 verses · 1 mark"
    var contentsLabel: String {
        var parts: [String] = []
        if !verses.isEmpty { parts.append(verses.count == 1 ? "1 verse" : "\(verses.count) verses") }
        if !moments.isEmpty { parts.append(moments.count == 1 ? "1 mark" : "\(moments.count) marks") }
        return parts.isEmpty ? "Transcript" : parts.joined(separator: " · ")
    }

    func matches(_ query: String) -> Bool {
        [title, speaker, congregation, notes].contains { $0?.localizedCaseInsensitiveContains(query) == true }
            || verses.contains { $0.citation.displayShort.localizedCaseInsensitiveContains(query) }
            || moments.contains {
                $0.note.localizedCaseInsensitiveContains(query) || $0.quote.localizedCaseInsensitiveContains(query)
            }
            || transcript.contains { $0.text.localizedCaseInsensitiveContains(query) }
    }

    /// Everything as plain text, for the share sheet.
    var shareText: String {
        var sections = [
            [title, byline, startedAt.formatted(date: .long, time: .shortened)].compactMap { $0 }.joined(separator: "\n"),
        ]
        if let notes { sections.append("NOTES\n\(notes)") }
        if !moments.isEmpty {
            sections.append("MARKS\n" + moments.map { moment in
                let head = "\(TimeFormat.elapsed(moment.time))  \(moment.quote)"
                return moment.note.isEmpty ? head : "\(head)\nNote: \(moment.note)"
            }.joined(separator: "\n\n"))
        }
        if !verses.isEmpty {
            sections.append("VERSES\n" + verses.map { verse in
                [verse.citation.displayShort, verse.url?.absoluteString].compactMap { $0 }.joined(separator: "\n")
            }.joined(separator: "\n"))
        }
        if !transcript.isEmpty {
            sections.append("TRANSCRIPT\n" + transcript.map {
                "\(TimeFormat.elapsed($0.time))  \($0.text)"
            }.joined(separator: "\n"))
        }
        return sections.joined(separator: "\n\n")
    }
}
