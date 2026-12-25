//
//  PassagePane.swift
//  Recito
//
//  A verse, however it can be shown: plain text when the Bible is on this
//  device, otherwise its jw.org page.
//

import SwiftUI

struct PassagePane: View {
    let verse: HeardVerse
    var showsHeader = true
    let onClose: () -> Void

    @EnvironmentObject private var bible: BibleLibrary

    var body: some View {
        if let passage = bible.passage(for: verse.citation) {
            BibleVerseView(citation: verse.citation, verses: passage, url: verse.url, onClose: onClose)
        } else {
            VersePaneView(citation: verse.citation, url: verse.url, showsHeader: showsHeader, onDone: onClose)
        }
    }
}
