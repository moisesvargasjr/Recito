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
    @EnvironmentObject private var bible: BibleLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmsClose = false
    @State private var showsBibleSetup = false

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
        .sheet(isPresented: $showsBibleSetup) { BibleSetupSheet(library: bible) }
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
                versePane(verse, showsHeader: plan.showsVerseHeader)
                    .placed(in: frame)
                    .transition(.opacity)
            }
            ListeningPanel(model: model, onBibleSetup: bible.isInstalled ? nil : { showsBibleSetup = true })
                .placed(in: plan.list)
        }
        .animation(.easeInOut(duration: 0.25), value: plan)
    }

    /// Plain text when the Bible is on this device, otherwise the jw.org page.
    @ViewBuilder private func versePane(_ verse: HeardVerse, showsHeader: Bool) -> some View {
        if let passage = bible.passage(for: verse.citation) {
            BibleVerseView(citation: verse.citation, verses: passage, url: verse.url, onClose: model.closeVerse)
        } else {
            VersePaneView(
                citation: verse.citation, url: verse.url, showsHeader: showsHeader, onDone: model.closeVerse
            )
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close") {
                if model.verses.isEmpty { close() } else { confirmsClose = true }
            }
            .accessibilityIdentifier(AXID.Listening.close)
        }
        ToolbarItem(placement: .primaryAction) {
            Button { showsBibleSetup = true } label: {
                Label("Bible Text", systemImage: "book")
            }
            .accessibilityIdentifier(AXID.Bible.setupButton)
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
    /// Nil once the Bible text is on this device.
    let onBibleSetup: (() -> Void)?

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
            if let onBibleSetup, !model.isActive { setupHint(onBibleSetup) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 420)
        .padding(.horizontal, Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func setupHint(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                Image(systemName: "book")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show just the verse text")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Download the Bible once and verses open in large type, even without internet.")
                        .font(.footnote)
                        .foregroundStyle(Theme.ink2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink3)
                    .accessibilityHidden(true)
            }
            .padding(Spacing.lg)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
        }
        .buttonStyle(.plain)
        .padding(.top, Spacing.lg)
        .accessibilityIdentifier(AXID.Bible.setupHint)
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
