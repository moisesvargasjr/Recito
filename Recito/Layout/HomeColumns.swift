//
//  HomeColumns.swift
//  Recito
//
//  One column of rows, or two when there's width. On an iPhone Duo opened flat
//  the gap between the two sits on the fold.
//

import SwiftUI

struct HomeColumns: Equatable {
    static let twoColumnMinWidth: CGFloat = 640

    let count: Int
    /// Set when the columns follow a fold: exact widths around it.
    let split: LibraryGridPlan.Split?

    static func make(containerWidth: CGFloat, isRegular: Bool, divisions: [CGRect]) -> HomeColumns {
        let plan = LibraryGridPlan.make(containerWidth: containerWidth, isRegular: isRegular, divisions: divisions)
        if let split = plan.split { return HomeColumns(count: 2, split: split) }
        return HomeColumns(count: containerWidth >= twoColumnMinWidth ? 2 : 1, split: nil)
    }

    var gridItems: [GridItem] { count == 2 ? pair : [GridItem(.flexible(), alignment: .top)] }

    /// Two side-by-side cells at any width (the Listen and Speak doors).
    var pair: [GridItem] {
        if let split {
            return [
                GridItem(.fixed(split.leadingWidth), spacing: split.gutter, alignment: .top),
                GridItem(.fixed(split.trailingWidth), alignment: .top),
            ]
        }
        return Array(repeating: GridItem(.flexible(), spacing: Spacing.md, alignment: .top), count: 2)
    }

    /// UI-test diagnostics, e.g. `columns=2`.
    var diagnostics: String { "columns=\(count)" }
}
