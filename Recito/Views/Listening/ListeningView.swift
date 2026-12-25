//
//  ListeningView.swift
//  Recito
//
//  Listening mode's screen: the open verse, the verses heard so far, and one
//  Listen/Stop button. Built to sit on a table and be glanced at.
//

import AVFoundation
import SwiftUI

struct ListeningView: View {
    @StateObject private var model: ListeningViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmsClose = false

    init(model: @autoclosure @escaping () -> ListeningViewModel) {
        _model = StateObject(wrappedValue: model())
    }

    var body: some View {
        NavigationStack {
            FoldSizeReader { size, fold in
                panes(ListeningLayoutPlan.resolve(
                    size: size,
                    divisions: fold.divisions,
                    activeDivisions: fold.activeDivisions,
                    showsVerse: model.selected != nil
                ))
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Listening")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .confirmationDialog("Close Listening?", isPresented: $confirmsClose, titleVisibility: .visible) {
                Button("Close", role: .destructive, action: close)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The verses from this talk aren't saved. Share them first if you want to keep them.")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Listening.root)
        .keepAwake(model.isActive)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            model.interrupted()
        }
        .onChange(of: scenePhase) { phase in
            // No background audio yet, so iOS would cut the microphone silently.
            if phase == .background { model.interrupted() }
        }
        .onDisappear { model.stop() }
    }

    private func panes(_ plan: ListeningLayoutPlan) -> some View {
        ZStack(alignment: .topLeading) {
            if let frame = plan.verse, let verse = model.selected {
                VersePaneView(
                    citation: verse.citation,
                    url: verse.url,
                    showsHeader: plan.showsVerseHeader,
                    onDone: model.closeVerse
                )
                    .placed(in: frame)
                    .transition(.opacity)
            }
            ListeningPanel(model: model)
                .placed(in: plan.list)
        }
        .animation(.easeInOut(duration: 0.25), value: plan)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close") {
                if model.verses.isEmpty { close() } else { confirmsClose = true }
            }
            .accessibilityIdentifier(AXID.Listening.close)
        }
        ToolbarItem(placement: .primaryAction) {
            ShareLink(item: model.shareText) {
                Label("Share Verses", systemImage: "square.and.arrow.up")
            }
            .disabled(model.verses.isEmpty)
            .accessibilityIdentifier(AXID.Listening.share)
        }
    }

    private func close() {
        model.stop()
        dismiss()
    }
}

/// The list of verses with the Listen/Stop button under it.
private struct ListeningPanel: View {
    @ObservedObject var model: ListeningViewModel

    var body: some View {
        VStack(spacing: 0) {
            if model.verses.isEmpty {
                emptyState
            } else {
                list
            }
            controls
        }
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: model.isActive ? "waveform" : "ear")
                .font(.largeTitle)
                .foregroundStyle(model.isActive ? Theme.accent : Theme.ink3)
                .accessibilityHidden(true)
            Text(model.isActive ? "Listening for scriptures" : "Ready to listen")
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
            Text("When the speaker mentions a verse in Spanish, it opens here.")
                .font(.body)
                .foregroundStyle(Theme.ink2)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 420)
        .padding(.horizontal, Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: Spacing.sm) {
                ForEach(model.verses.reversed()) { verse in
                    row(verse)
                }
            }
            .padding(Spacing.lg)
        }
    }

    private func row(_ verse: HeardVerse) -> some View {
        let isOpen = verse.id == model.selectedID
        return Button { model.toggle(verse.id) } label: {
            HStack(spacing: Spacing.md) {
                Text(verse.citation.displayShort)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isOpen ? Theme.accent : Theme.ink)
                Spacer(minLength: Spacing.sm)
                Text(Duration.seconds(verse.heardAt).formatted(.time(pattern: .minuteSecond)))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.ink2)
                    .accessibilityLabel("Heard at \(Duration.seconds(verse.heardAt).formatted(.units(width: .wide)))")
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity, minHeight: Spacing.hitTarget)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityHint(isOpen ? "Closes the verse" : "Opens the verse")
        .accessibilityIdentifier(AXID.Listening.verse(verse.id))
    }

    private var controls: some View {
        VStack(spacing: Spacing.sm) {
            if let notice = model.notice {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(Theme.ink2)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier(AXID.Listening.notice)
            } else if model.isActive, !model.caption.isEmpty {
                Text(model.caption)
                    .font(.footnote)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .truncationMode(.head)
                    // It changes several times a second; don't read it aloud.
                    .accessibilityHidden(true)
                    .accessibilityIdentifier(AXID.Listening.caption)
            }
            Button {
                if model.isActive { model.stop() } else { Task { await model.start() } }
            } label: {
                Label(title, systemImage: model.isActive ? "stop.fill" : "mic.fill")
                    .fontWeight(.semibold)
                    .frame(maxWidth: 420, minHeight: Spacing.hitTarget)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.isActive ? .red : .blue)
            .accessibilityIdentifier(AXID.Listening.toggle)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
    }

    private var title: String {
        switch model.phase {
        case .idle: return "Listen"
        case .starting: return "Starting…"
        case .listening: return "Stop"
        case .stopped: return "Keep Listening"
        }
    }
}

/// Window size plus fold regions, in the content's own space.
private struct FoldSizeReader<Content: View>: View {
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

private extension View {
    func placed(in rect: CGRect) -> some View {
        frame(width: rect.width, height: rect.height)
            .clipped()
            .offset(x: rect.minX, y: rect.minY)
    }
}
