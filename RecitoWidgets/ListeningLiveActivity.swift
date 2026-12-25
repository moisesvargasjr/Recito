//
//  ListeningLiveActivity.swift
//  RecitoWidgets
//
//  The verse being discussed, on the Lock Screen, in StandBy and in the
//  Dynamic Island.
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct ListeningLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ListeningActivityAttributes.self) { context in
            LockScreenView(startedAt: context.attributes.startedAt, state: context.state)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    StateIcon(state: context.state).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Elapsed(startedAt: context.attributes.startedAt, state: context.state).padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.reference ?? "Listening").font(.headline).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        Text(context.state.detail)
                            .font(.subheadline)
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if context.state.isListening { MarkButton() }
                    }
                }
            } compactLeading: {
                StateIcon(state: context.state)
            } compactTrailing: {
                if let reference = context.state.reference {
                    Text(reference).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: 92)
                } else {
                    Elapsed(startedAt: context.attributes.startedAt, state: context.state)
                }
            } minimal: {
                StateIcon(state: context.state)
            }
        }
    }
}

private extension ListeningActivityAttributes.ContentState {
    /// The line under the reference, or in its place.
    var detail: String {
        if !isListening { return "Paused. Open Recito to keep listening." }
        if let passage { return passage }
        return reference == nil ? "Scriptures appear here as they're mentioned." : "Open Recito to read it."
    }
}

private struct LockScreenView: View {
    let startedAt: Date
    let state: ListeningActivityAttributes.ContentState

    /// True in StandBy, where it's read from across a table.
    @Environment(\.isActivityFullscreen) private var isFullscreen

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                StateIcon(state: state)
                Text(state.reference ?? "Listening")
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Elapsed(startedAt: startedAt, state: state)
            }
            HStack(alignment: .bottom, spacing: 12) {
                passage
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                if state.isListening, !isFullscreen { MarkButton() }
            }
        }
        .padding(isFullscreen ? 10 : 16)
        .foregroundStyle(.white)
        .frame(height: isFullscreen ? nil : 156)
    }

    /// The largest size that shows the whole passage; very long ones are cut.
    private var passage: some View {
        ViewThatFits(in: .vertical) {
            ForEach([24, 21, 18, 16, 14, 12] as [CGFloat], id: \.self) { size in
                Text(state.detail).font(.system(size: size)).fixedSize(horizontal: false, vertical: true)
            }
            Text(state.detail).font(.system(size: 12))
        }
    }
}

private struct StateIcon: View {
    let state: ListeningActivityAttributes.ContentState

    var body: some View {
        Image(systemName: state.isListening ? "waveform" : "pause.fill")
            .foregroundStyle(.blue)
            .accessibilityLabel(state.isListening ? "Listening" : "Paused")
    }
}

private struct Elapsed: View {
    let startedAt: Date
    let state: ListeningActivityAttributes.ContentState

    var body: some View {
        if state.isListening {
            Text(startedAt, style: .timer)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 64, alignment: .trailing)
        }
    }
}

private struct MarkButton: View {
    var body: some View {
        Button(intent: MarkMomentIntent()) {
            Image(systemName: "bookmark.fill")
                .font(.title3)
                .frame(width: 48, height: 48)
                .background(.white.opacity(0.2), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Mark This Moment")
    }
}
