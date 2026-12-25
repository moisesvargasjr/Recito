//
//  ListeningAXID.swift
//  Recito
//
//  Accessibility identifiers for Listening mode.
//

import Foundation

extension AXID {
    enum Listening {
        static let root = "listening.root"
        static let open = "library.listenButton"
        static let close = "listening.close"
        static let toggle = "listening.toggle"
        static let share = "listening.share"
        static let caption = "listening.caption"
        static let notice = "listening.notice"
        static func verse(_ id: String) -> String { "listening.verse.\(id)" }
    }
}
