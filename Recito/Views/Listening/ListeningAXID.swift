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
        static func verse(_ id: String) -> String { "listening.verse.\(id)" }
    }
}
