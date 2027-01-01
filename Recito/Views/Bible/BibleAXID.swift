//
//  BibleAXID.swift
//  Recito
//
//  Accessibility identifiers for the plain-text verse and the Bible setup.
//

import Foundation

extension AXID {
    enum Bible {
        static let verse = "bible.verse"
        static let text = "bible.verse.text"
        static let openInJWLibrary = "bible.verse.openInJWLibrary"
        static let close = "bible.verse.close"
        static let fix = "bible.verse.fix"
        static let setupHint = "bible.setupHint"
        static let setupButton = "bible.setupButton"
        static let setup = "bible.setup"
        static let download = "bible.setup.download"
        static let choose = "bible.setup.choose"
        static let remove = "bible.setup.remove"
        static let done = "bible.setup.done"
    }

    enum PassagePicker {
        static let root = "passagePicker.root"
        static let cancel = "passagePicker.cancel"
        static let remove = "passagePicker.remove"
        static func suggestion(_ book: Int) -> String { "passagePicker.suggestion.\(book)" }
        static func book(_ book: Int) -> String { "passagePicker.book.\(book)" }
        static func chapter(_ number: Int) -> String { "passagePicker.chapter.\(number)" }
        static func verse(_ number: Int) -> String { "passagePicker.verse.\(number)" }
    }
}
