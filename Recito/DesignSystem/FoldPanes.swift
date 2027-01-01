//
//  FoldPanes.swift
//  Recito
//
//  Reading the fold and placing views around it.
//

import SwiftUI

/// Window size plus fold regions, in the content's own space.
struct FoldSizeReader<Content: View>: View {
    @ViewBuilder let content: (CGSize, FoldSnapshot) -> Content

    var body: some View {
        GeometryReader { proxy in
            if #available(iOS 27.1, *) {
                content(proxy.size, proxy.foldSnapshot)
            } else {
                content(proxy.size, .empty)
            }
        }
    }
}

extension View {
    func placed(in rect: CGRect) -> some View {
        frame(width: rect.width, height: rect.height)
            .clipped()
            .offset(x: rect.minX, y: rect.minY)
    }
}
