//
//  TwoPanePlan.swift
//  Recito
//
//  Two reading areas that never cross an iPhone Duo's fold: above and below it
//  when the phone stands folded, side by side when there's width.
//

import CoreGraphics

nonisolated struct TwoPanePlan: Equatable, Sendable {
    let first: CGRect
    let second: CGRect

    /// One above the other, around the hinge.
    var isStacked: Bool { second.minY >= first.maxY }

    static let sideBySideMinWidth: CGFloat = 640

    /// Nil when one column reads better.
    static func resolve(size: CGSize, divisions: [CGRect], activeDivisions: [CGRect]) -> TwoPanePlan? {
        if let halves = TabletopSplit.compute(size: size, activeDivisions: activeDivisions) {
            return TwoPanePlan(first: halves.top, second: halves.bottom)
        }
        let isBook = activeDivisions.contains { $0.height > $0.width }
        guard isBook || (size.width >= sideBySideMinWidth && size.width > size.height) else { return nil }
        let fold = divisions.first {
            $0.height > $0.width && $0.minX > size.width * 0.3 && $0.maxX < size.width * 0.7
        }
        let end = fold?.minX ?? (size.width / 2).rounded()
        let start = fold?.maxX ?? end
        return TwoPanePlan(
            first: CGRect(x: 0, y: 0, width: end, height: size.height),
            second: CGRect(x: start, y: 0, width: size.width - start, height: size.height)
        )
    }
}
