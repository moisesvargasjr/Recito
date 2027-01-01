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
    /// The rest of the chapter around the verse, when the text is here.
    var showsChapter = false
    /// Both set, they offer a button to pick another passage or remove this one.
    var onFix: ((ScriptureCitation) -> Void)?
    var onRemove: (() -> Void)?
    let onClose: () -> Void

    @EnvironmentObject private var bible: BibleLibrary
    @State private var isFixing = false

    var body: some View {
        content
            .sheet(isPresented: $isFixing) {
                PassagePicker(current: citation, onPick: { onFix?($0) }, onRemove: { onRemove?() })
            }
    }

    private var fixAction: (() -> Void)? { onFix == nil || onRemove == nil ? nil : { isFixing = true } }

    @ViewBuilder private var content: some View {
        if prefersText, let passage = bible.passage(for: citation) {
            BibleVerseView(
                citation: citation, verses: passage, chapter: showsChapter ? bible.chapter(of: citation) : nil,
                url: url, smallestType: smallestType, onFix: fixAction, onClose: onClose
            )
        } else {
            VersePaneView(citation: citation, url: url, showsHeader: showsHeader, onFix: fixAction, onDone: onClose)
        }
    }
}
