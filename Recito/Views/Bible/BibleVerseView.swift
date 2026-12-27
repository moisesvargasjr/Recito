//
//  BibleVerseView.swift
//  Recito
//
//  Just the verse, as large as fits, to be read at a glance from a table. Uses
//  the typeface and bold settings from Text & Display.
//

import SwiftUI

struct BibleVerseView: View {
    let citation: ScriptureCitation
    let verses: [BibleVerse]
    let url: URL?
    var smallestType: CGFloat = 20
    let onClose: () -> Void

    private static let sizes: [CGFloat] = [48, 42, 36, 32, 28, 25, 22, 20]

    @EnvironmentObject private var settings: DisplaySettings
    @Environment(\.openURL) private var openURL
    /// Follows the system text size on top of the size chosen to fit.
    @ScaledMetric(relativeTo: .body) private var systemScale: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            // Largest size that shows the whole passage; long ones scroll.
            ViewThatFits(in: .vertical) {
                ForEach(Self.sizes.filter { $0 >= smallestType }, id: \.self) { passage($0) }
                ScrollView { passage(max(22, smallestType)) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Theme.surface)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Bible.verse)
    }

    private var header: some View {
        HStack(spacing: 0) {
            // As the script or the speaker put it, since the text is Spanish.
            Text(citation.rawText)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Spacing.sm)
            if let url {
                iconButton("Open in JW Library", symbol: "arrow.up.forward.app", id: AXID.Bible.openInJWLibrary) {
                    openURL(url)
                }
            }
            iconButton("Close verse", symbol: "xmark", id: AXID.Bible.close, action: onClose)
                .keyboardShortcut(.cancelAction)
        }
        .padding(.leading, Spacing.xl)
        .padding(.trailing, Spacing.sm)
        .padding(.top, Spacing.sm)
    }

    private func iconButton(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .frame(minWidth: Spacing.hitTarget, minHeight: Spacing.hitTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Theme.ink2)
        .accessibilityIdentifier(id)
    }

    private func passage(_ size: CGFloat) -> some View {
        Text(Self.attributed(verses, size: size * systemScale, serif: settings.typeface.isSerif, bold: settings.boldText))
            .foregroundStyle(Theme.ink)
            .lineSpacing(size * 0.18)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.xl)
            .padding(.bottom, Spacing.lg)
            .accessibilityIdentifier(AXID.Bible.text)
    }

    /// Verse numbers appear only when there is more than one verse.
    private static func attributed(_ verses: [BibleVerse], size: CGFloat, serif: Bool, bold: Bool) -> AttributedString {
        var result = AttributedString()
        for (index, verse) in verses.enumerated() {
            if verses.count > 1 {
                // Poetry starts each verse on its own line.
                let isPoetry = index > 0 && (verse.text + verses[index - 1].text).contains("\n")
                let gap = index == 0 ? "" : isPoetry ? "\n" : " "
                var number = AttributedString(gap + "\(verse.number)\u{00A0}")
                number.font = .system(size: size * 0.5, weight: .bold)
                number.baselineOffset = size * 0.3
                number.foregroundColor = Theme.accent
                result += number
            }
            var text = AttributedString(verse.text)
            text.font = Typography.reading(size: size, serif: serif, bold: bold)
            result += text
        }
        return result
    }
}
