//
//  PassagePane.swift
//  Recito
//
//  A verse, however it can be shown: plain text when the Bible is on this
//  device, otherwise its jw.org page.
//

import SwiftUI

struct PassagePane: View {
    let citation: ScriptureCitation
    let url: URL?
    /// False shows the jw.org page even when the text is here.
    var prefersText = true
    /// The smallest type a long passage may shrink to before it scrolls.
    var smallestType: CGFloat = 20
    /// Off where the caller already names the verse and space is short.
    var showsHeader = true
    let onClose: () -> Void

    @EnvironmentObject private var bible: BibleLibrary

    var body: some View {
        if prefersText, let passage = bible.passage(for: citation) {
            BibleVerseView(
                citation: citation, verses: passage, url: url, smallestType: smallestType, onClose: onClose
            )
        } else {
            VersePaneView(citation: citation, url: url, showsHeader: showsHeader, onDone: onClose)
        }
    }
}
