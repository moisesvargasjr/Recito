//
//  AXID.swift
//  RecitoUITests
//
//  Mirror of the app's accessibility identifiers. The UI-test target cannot
//  import app code, so this file MUST carry the same strings as:
//    Recito/App/AccessibilityID.swift
//    Recito/Views/Reader/ReaderAXID.swift
//    Recito/Views/VersePane/VersePaneAXID.swift
//    Recito/Views/Listening/ListeningAXID.swift
//    Recito/Views/Bible/BibleAXID.swift
//    Recito/Views/Library/LibraryAccessibilityIDs.swift
//    Recito/Views/Sheets/SheetAccessibilityIDs.swift
//  scripts/check-axid-parity.sh fails when the two sides drift.
//

import Foundation

enum AXID {
    enum Library {
        static let root = "library.root"
        static let grid = "library.grid"
        static let importButton = "library.importButton"
        static let settingsButton = "library.settingsButton"
        static let showHiddenToggle = "library.showHiddenToggle"
        static let searchField = "library.searchField"
        static func card(_ id: String) -> String { "library.card.\(id)" }
        static func heard(_ id: String) -> String { "library.heard.\(id)" }
        static let speakButton = "library.speakButton"
        static let filter = "library.filter"
        static let overflowMenu = "library.overflowMenu"
        static let emptyState = "library.emptyState"
        static let emptyStateImport = "library.emptyState.import"
    }

    enum Reader {
        static let root = "reader.root"
        static let close = "reader.close"
        static let followMode = "reader.followMode"
        static let followModeAuto = "reader.followMode.auto"
        static let followModeVoice = "reader.followMode.voice"
        static let modeToggle = "reader.modeToggle"
        static let aa = "reader.aa"
        static let textSmaller = "reader.textSmaller"
        static let textLarger = "reader.textLarger"
        static let prev = "reader.prev"
        static let play = "reader.play"
        static let next = "reader.next"
        static let timer = "reader.timer"
        static let paceBar = "reader.paceBar"
        static let cueChip = "reader.cueChip"
        static let backToCurrent = "reader.backToCurrent"
        static let transportPanel = "reader.transportPanel"
        static let voiceStatus = "reader.voiceStatus"
        static func paragraph(_ index: Int) -> String { "reader.paragraph.\(index)" }
        static func outlineRow(_ index: Int) -> String { "reader.outlineRow.\(index)" }
        static let resume = "reader.resume"
        static let scriptureHold = "reader.scriptureHold"
        static let listening = "reader.listening"
        static let transportPanelDone = "reader.transportPanel.done"
        static let transportTimer = "reader.transportPanel.timer"
        static let voiceDebug = "reader.voiceDebug"
    }

    enum VersePane {
        static let root = "reader.versePane"
        static let title = "reader.versePane.title"
        static let done = "reader.versePane.done"
        static let openInJWLibrary = "reader.versePane.openInJWLibrary"
        static let web = "reader.versePane.web"
        static let loading = "reader.versePane.loading"
        static let error = "reader.versePane.error"
        static let retry = "reader.versePane.retry"
        static let errorOpenInJWLibrary = "reader.versePane.error.openInJWLibrary"
    }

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

    enum Pacing {
        static let root = "sheet.pacing.root"
        static let custom = "sheet.pacing.custom"
        static let stepper = "sheet.pacing.stepper"
        static let done = "sheet.pacing.done"
        static let cancel = "sheet.pacing.cancel"
        static func preset(_ minutes: Int) -> String { "sheet.pacing.preset.\(minutes)" }
        static let preview = "sheet.pacing.preview"
    }

    enum Text {
        static let root = "sheet.text.root"
        static let typeface = "sheet.text.typeface"
        static let textSize = "sheet.text.textSize"
        static let lineSpacing = "sheet.text.lineSpacing"
        static let boldText = "sheet.text.boldText"
        static let theme = "sheet.text.theme"
        static let keepAwake = "sheet.text.keepAwake"
        static let recognitionLanguage = "sheet.text.recognitionLanguage"
        static let autoOpenScripture = "sheet.text.autoOpenScripture"
        static let scriptureDestination = "sheet.text.scriptureDestination"
        static let voiceDebug = "sheet.text.voiceDebug"
        static let done = "sheet.text.done"
    }

    enum Import {
        static let root = "sheet.import.root"
        static let text = "sheet.import.text"
        static let title = "sheet.import.title"
        static let create = "sheet.import.create"
        static let cancel = "sheet.import.cancel"
        static let linkVault = "sheet.import.linkVault"
        static let mode = "sheet.import.mode"
        static let markdownFile = "sheet.import.markdownFile"
        static let filesApp = "sheet.import.filesApp"
        static let keyboardDone = "sheet.import.keyboardDone"
    }

    enum Edit {
        static let root = "sheet.edit.root"
        static let text = "sheet.edit.text"
        static let save = "sheet.edit.save"
        static let title = "sheet.edit.title"
        static let mode = "sheet.edit.mode"
        static let cancel = "sheet.edit.cancel"
        static let keyboardDone = "sheet.edit.keyboardDone"
    }
}
