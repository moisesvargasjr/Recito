//
//  ListeningLayoutPlan.swift
//  Recito
//
//  Where the verse and the list go: verse on the upright half when an iPhone
//  Duo stands folded, side by side when there's width, stacked otherwise.
//

import CoreGraphics

nonisolated struct ListeningLayoutPlan: Equatable {
    /// Nil when no verse is open and the list can use the whole window. While
    /// half folded it's always set, so nothing sits on the hinge.
    let verse: CGRect?
    let list: CGRect

    /// Low enough for a closed iPhone Duo on its side, which is too short to
    /// stack a verse, the list and the buttons.
    static let sideBySideMinWidth: CGFloat = 540
    /// Below this height the verse text needs the room its title bar would take.
    static let headerMinHeight: CGFloat = 420
    private static let verseShare: CGFloat = 0.62
    /// Stacked, room for the Verses/Transcript switch, one whole row and the
    /// buttons. Only a closed iPhone Duo is short enough to need it.
    static let listMinHeight: CGFloat = 266

    var showsVerseHeader: Bool { (verse?.height ?? 0) >= Self.headerMinHeight }

    static func resolve(
        size: CGSize,
        divisions: [CGRect],
        activeDivisions: [CGRect],
        showsVerse: Bool
    ) -> ListeningLayoutPlan {
        // Folded: something to read on the upright half, controls on the flat one.
        if let halves = TabletopSplit.compute(size: size, activeDivisions: activeDivisions) {
            return ListeningLayoutPlan(verse: halves.top, list: halves.bottom)
        }
        let isBook = activeDivisions.contains { $0.height > $0.width }
        guard showsVerse || isBook else {
            return ListeningLayoutPlan(verse: nil, list: CGRect(origin: .zero, size: size))
        }
        if isBook || (size.width >= sideBySideMinWidth && size.width > size.height) {
            // Split on a vertical fold when there is one near the middle.
            let fold = divisions.first {
                $0.height > $0.width && $0.minX > size.width * 0.3 && $0.maxX < size.width * 0.7
            }
            let end = fold?.minX ?? (size.width * verseShare).rounded()
            let start = fold?.maxX ?? end
            return ListeningLayoutPlan(
                verse: CGRect(x: 0, y: 0, width: end, height: size.height),
                list: CGRect(x: start, y: 0, width: size.width - start, height: size.height)
            )
        }
        let split = max(size.height / 2, min(size.height * verseShare, size.height - listMinHeight)).rounded()
        return ListeningLayoutPlan(
            verse: CGRect(x: 0, y: 0, width: size.width, height: split),
            list: CGRect(x: 0, y: split, width: size.width, height: size.height - split)
        )
    }
}
