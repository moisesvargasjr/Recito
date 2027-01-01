//
//  ChapterScroll.swift
//  Recito
//
//  A chapter opened at one verse. Turning the phone rewraps every verse above,
//  so the verse at the top is remembered and put back.
//

import SwiftUI

struct ChapterScroll<Row: View>: View {
    let verses: [BibleVerse]
    /// The verse to open at.
    let target: Int
    @ViewBuilder let row: (BibleVerse) -> Row

    /// Not view state: it changes while scrolling and draws nothing.
    private final class Place {
        var top: Int?
        /// Of the layout `top` was read from.
        var width: CGFloat = 0
        var heldUntil = Date.distantPast
        var isHeld: Bool { Date() < heldUntil }
    }
    @State private var place = Place()
    @State private var holding: Task<Void, Never>?

    private let space = "chapter"
    /// After a turn the system goes on moving the text for over a second. Until
    /// this has passed, only the person's own drag counts as scrolling.
    private static var holdTime: TimeInterval { 3 }

    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView {
                    // Not lazy: `scrollTo` needs every row's real height.
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        ForEach(verses, id: \.number) { verse in
                            row(verse).id(verse.number).background(marker(verse.number, width: geo.size.width))
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.xxl)
                }
                .coordinateSpace(name: space)
                .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { [place] _ in
                    place.heldUntil = .distantPast
                })
                .onPreferenceChange(TopVerse.self) { [place] mark in
                    guard let mark, !place.isHeld, mark.width == place.width else { return }
                    place.top = mark.verse
                }
                .onAppear {
                    place.width = geo.size.width
                    hold(target, proxy)
                }
                .onDisappear { holding?.cancel() }
                .onChange(of: target) { hold($0, proxy) }
                .onChange(of: geo.size.width) { width in
                    place.width = width
                    hold(place.top ?? target, proxy)
                }
            }
        }
    }

    private func hold(_ verse: Int, _ proxy: ScrollViewProxy) {
        place.top = verse
        place.heldUntil = Date().addingTimeInterval(Self.holdTime)
        holding?.cancel()
        // Again and again, since the system's own moves aren't always reported.
        // Costs nothing once the verse is in place.
        holding = Task { [place] in
            while !Task.isCancelled, place.isHeld {
                proxy.scrollTo(verse, anchor: .top)
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    private func marker(_ verse: Int, width: CGFloat) -> some View {
        GeometryReader { row in
            let frame = row.frame(in: .named(space))
            // The first verse still showing more than a sliver.
            Color.clear.preference(
                key: TopVerse.self,
                value: frame.maxY > 24 ? TopVerse.Mark(verse: verse, width: width) : nil
            )
        }
    }
}

private struct TopVerse: PreferenceKey {
    struct Mark: Equatable {
        let verse: Int
        let width: CGFloat
    }

    static let defaultValue: Mark? = nil

    static func reduce(value: inout Mark?, nextValue: () -> Mark?) {
        guard let next = nextValue() else { return }
        if value.map({ next.verse < $0.verse }) ?? true { value = next }
    }
}
