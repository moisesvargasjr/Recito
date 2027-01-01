//
//  LiveTranscriptView.swift
//  Recito
//
//  What's being said, as it's said. Follows the newest words until you scroll
//  back, then waits for you to return.
//

import SwiftUI

struct LiveTranscriptView: View {
    let lines: [HeardTalk.Line]
    /// Still being recognized, so shown lighter: it may change.
    let phrase: String

    @State private var isFollowing = true
    @State private var isAtEnd = true
    @State private var pulledBack = Date.distantPast
    /// A quick flick lifts off before the text has moved away from the end.
    private static let flickTime: TimeInterval = 1
    private static let end = "end"
    private static let space = "transcript"
    /// Closer to the bottom than this counts as being there.
    private static let slack: CGFloat = 24

    var body: some View {
        GeometryReader { geo in
            transcript(height: geo.size.height)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Listening.transcript)
    }

    private func transcript(height: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.md) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(TimeFormat.elapsed(line.time))
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(Theme.ink2)
                            Text(line.text).font(.body).foregroundStyle(Theme.ink)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if !phrase.isEmpty { Text(phrase).font(.body).foregroundStyle(Theme.ink2) }
                    Color.clear.frame(height: 1).id(Self.end)
                        .accessibilityHidden(true)
                        .background(GeometryReader { end in
                            Color.clear.preference(
                                key: AtEnd.self,
                                value: end.frame(in: .named(Self.space)).maxY <= height + Self.slack
                            )
                        })
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .coordinateSpace(name: Self.space)
            .onPreferenceChange(AtEnd.self) { atEnd in
                isAtEnd = atEnd
                if atEnd {
                    isFollowing = true
                } else if Date().timeIntervalSince(pulledBack) < Self.flickTime {
                    isFollowing = false
                }
            }
            // Only a drag stops following: new words also push the end away.
            .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { drag in
                guard drag.translation.height > 0 else { return }
                pulledBack = Date()
                if !isAtEnd { isFollowing = false }
            })
            .onAppear { proxy.scrollTo(Self.end, anchor: .bottom) }
            .onChange(of: phrase) { _ in follow(proxy) }
            .onChange(of: lines.count) { _ in follow(proxy) }
            .overlay(alignment: .bottom) {
                if !isFollowing { jumpButton(proxy) }
            }
        }
    }

    private func follow(_ proxy: ScrollViewProxy) {
        if isFollowing { proxy.scrollTo(Self.end, anchor: .bottom) }
    }

    private func jumpButton(_ proxy: ScrollViewProxy) -> some View {
        Button {
            isFollowing = true
            proxy.scrollTo(Self.end, anchor: .bottom)
        } label: {
            Label("Latest", systemImage: "arrow.down")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, Spacing.lg)
                .frame(minHeight: Spacing.hitTarget)
                .background(Theme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .padding(.bottom, Spacing.sm)
        .accessibilityIdentifier(AXID.Listening.jumpToLive)
    }
}

private struct AtEnd: PreferenceKey {
    /// The end isn't even loaded when it's far away.
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
