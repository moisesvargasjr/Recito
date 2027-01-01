//
//  ListeningAXID.swift
//  Recito
//
//  Accessibility identifiers for Listening mode.
//

import Foundation

extension AXID {
    enum Heard {
        static let root = "heard.root"
        static let title = "heard.title"
        static let share = "heard.share"
        static let more = "heard.more"
        static let moment = "heard.moment"
        static let transcript = "heard.transcript"
        static let noteField = "heard.noteField"
        static let noteSave = "heard.noteSave"
        static let editDetails = "heard.editDetails"
        static let detailsTitle = "heard.details.title"
        static let detailsSpeaker = "heard.details.speaker"
        static let detailsCongregation = "heard.details.congregation"
        static let detailsNotes = "heard.details.notes"
        static let detailsSave = "heard.details.save"
        static func verse(_ id: String) -> String { "heard.verse.\(id)" }
    }

    enum Listening {
        static let root = "listening.root"
        static let open = "library.listenButton"
        static let close = "listening.close"
        static let toggle = "listening.toggle"
        static let finish = "listening.finish"
        static let mark = "listening.mark"
        static let note = "listening.note"
        static let moment = "listening.moment"
        static let caption = "listening.caption"
        static let notice = "listening.notice"
        static let mode = "listening.mode"
        static let transcript = "listening.transcript"
        static let jumpToLive = "listening.jumpToLive"
        static let details = "listening.details"
        static func verse(_ id: String) -> String { "listening.verse.\(id)" }
    }
}
