//
//  ListeningView.swift
//  Recito
//
//  Listening mode's screen: the open verse, what was heard so far, and a big
//  button to mark the moment. Built to sit on a table and be glanced at.
//

import AVFoundation
import SwiftUI

struct ListeningView: View {
    @StateObject private var model: ListeningViewModel
    @EnvironmentObject private var bible: BibleLibrary
    @Environment(\.dismiss) private var dismiss
    @State private var showsBibleSetup = false
    @State private var editing: HeardTalk.Moment?
    @State private var fixing: HeardVerse?
    @State private var editsDetails = false
    /// Called with the saved talk, if there was anything to save.
    private let onFinish: (HeardTalk.ID) -> Void

    init(model: @autoclosure @escaping () -> ListeningViewModel, onFinish: @escaping (HeardTalk.ID) -> Void) {
        _model = StateObject(wrappedValue: model())
        self.onFinish = onFinish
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
            .pinnedNavigationBar()
            .toolbar { toolbar }
        }
        .sheet(isPresented: $showsBibleSetup) { BibleSetupSheet(library: bible) }
        .sheet(item: $editing) { moment in
            NoteSheet(moment: model.moments.first { $0.id == moment.id } ?? moment) { model.setNote($0, on: moment.id) }
        }
        .sheet(item: $fixing) { verse in
            PassagePicker(
                current: verse.citation, onPick: { model.fix(verse.id, to: $0) }, onRemove: { model.remove(verse.id) }
            )
        }
        .sheet(isPresented: $editsDetails) {
            TalkDetailsSheet(
                details: model.details, defaultTitle: HeardTalk.defaultTitle(for: model.startedAt ?? Date()),
                onSave: model.setDetails
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Listening.root)
        .keepAwake(model.isActive)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            model.interrupted()
        }
        .onAppear {
            if #available(iOS 17.0, *) { MarkMomentIntent.onMark = { [model] in model.mark() } }
        }
        .onDisappear {
            if #available(iOS 17.0, *) { MarkMomentIntent.onMark = nil }
            model.close()
        }
    }

    private func panes(_ plan: ListeningLayoutPlan) -> some View {
        ZStack(alignment: .topLeading) {
            if let frame = plan.verse {
                Group {
                    if let verse = model.selected {
                        PassagePane(
                            citation: verse.citation, url: verse.url,
                            showsHeader: plan.showsVerseHeader,
                            showsChapter: true, onFix: { model.fix(verse.id, to: $0) },
                            onRemove: { model.remove(verse.id) }, onClose: model.closeVerse
                        )
                    } else {
                        ListeningStatusView(isActive: model.isActive, onBibleSetup: setupAction)
                    }
                }
                .placed(in: frame)
                .transition(.opacity)
            }
            ListeningPanel(
                model: model,
                showsStatus: plan.verse == nil,
                isShort: plan.list.height < ListeningPanel.shortHeight,
                onBibleSetup: setupAction,
                onEdit: { editing = $0 },
                onFix: { fixing = $0 }
            )
                .placed(in: plan.list)
        }
        .animation(.easeInOut(duration: 0.25), value: plan)
    }

    private var setupAction: (() -> Void)? {
        bible.isInstalled ? nil : { showsBibleSetup = true }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            // Nothing to lose before it starts; after that, closing means saving.
            if model.startedAt == nil {
                Button("Close", action: finish)
                    .accessibilityIdentifier(AXID.Listening.close)
            } else {
                Button("Finish", action: finish)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier(AXID.Listening.finish)
            }
        }
        ToolbarItem(placement: .principal) {
            if let startedAt = model.startedAt, model.isActive {
                Label { Text(startedAt, style: .timer).monospacedDigit() } icon: { Image(systemName: "waveform") }
                    .labelStyle(.titleAndIcon)
                    .font(.headline)
            } else {
                Text("Listening").font(.headline)
            }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Button { editsDetails = true } label: {
                Label("Talk Details", systemImage: "info.circle")
            }
            .accessibilityIdentifier(AXID.Listening.details)
            Button { showsBibleSetup = true } label: {
                Label("Bible Text", systemImage: "book")
            }
            .accessibilityIdentifier(AXID.Bible.setupButton)
        }
    }

    private func finish() {
        model.stop()
        if let id = model.record?.id { onFinish(id) }
        dismiss()
    }
}

/// What the app is doing before there's a verse to show.
private struct ListeningStatusView: View {
    let isActive: Bool
    /// Nil once the Bible text is on this device.
    let onBibleSetup: (() -> Void)?

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: isActive ? "waveform" : "ear")
                .font(.largeTitle)
                .foregroundStyle(isActive ? Theme.accent : Theme.ink3)
                .accessibilityHidden(true)
            Text(isActive ? "Listening for scriptures" : "Ready to listen")
                .font(.title2.bold())
                .foregroundStyle(Theme.ink)
            Text("When the speaker mentions a verse in Spanish, it opens here.")
                .font(.body)
                .foregroundStyle(Theme.ink2)
            if let onBibleSetup, !isActive { setupHint(onBibleSetup) }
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
}

/// What was heard, with the Listen or Mark button under it.
private struct ListeningPanel: View {
    @ObservedObject var model: ListeningViewModel
    /// False when the status has the other half of a folded phone.
    let showsStatus: Bool
    /// Gives the caption's line to the list, as on a closed iPhone Duo.
    let isShort: Bool
    static let shortHeight: CGFloat = 280
    let onBibleSetup: (() -> Void)?
    let onEdit: (HeardTalk.Moment) -> Void
    let onFix: (HeardVerse) -> Void

    private enum Mode { case verses, transcript }
    @State private var mode = Mode.verses

    var body: some View {
        VStack(spacing: 0) {
            if model.startedAt != nil { modePicker }
            if mode == .transcript, model.startedAt != nil {
                LiveTranscriptView(lines: model.transcript, phrase: model.phrase)
            } else if !model.verses.isEmpty || !model.moments.isEmpty {
                list
            } else if showsStatus {
                ListeningStatusView(isActive: model.isActive, onBibleSetup: onBibleSetup)
            } else {
                Spacer()
            }
            controls
        }
    }

    private var modePicker: some View {
        Picker("Show", selection: $mode) {
            Text("Verses").tag(Mode.verses)
            Text("Transcript").tag(Mode.transcript)
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 420)
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
        .accessibilityIdentifier(AXID.Listening.mode)
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: Spacing.sm) {
                ForEach(entries) { entry in
                    switch entry {
                    case .verse(let verse): row(verse)
                    case .moment(let moment): momentRow(moment)
                    }
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, isShort ? Spacing.sm : Spacing.lg)
        }
    }

    private enum Entry: Identifiable {
        case verse(HeardVerse), moment(HeardTalk.Moment)

        var id: String {
            switch self {
            case .verse(let verse): return verse.id
            case .moment(let moment): return moment.id.uuidString
            }
        }

        var time: TimeInterval {
            switch self {
            case .verse(let verse): return verse.heardAt
            case .moment(let moment): return moment.time
            }
        }
    }

    /// Newest first.
    private var entries: [Entry] {
        (model.verses.map(Entry.verse) + model.moments.map(Entry.moment)).sorted { $0.time > $1.time }
    }

    private func momentRow(_ moment: HeardTalk.Moment) -> some View {
        Button { onEdit(moment) } label: {
            HStack(spacing: Spacing.md) {
                Image(systemName: "bookmark.fill")
                    .foregroundStyle(Theme.ink2)
                    .accessibilityHidden(true)
                Text(moment.note.isEmpty ? "Marked moment" : moment.note)
                    .font(.body)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: Spacing.sm)
                Text(TimeFormat.elapsed(moment.time))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.ink2)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity, minHeight: Spacing.hitTarget)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.group))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Adds a note")
        .accessibilityIdentifier(AXID.Listening.moment)
    }

    private func row(_ verse: HeardVerse) -> some View {
        let isOpen = verse.id == model.selectedID
        return Button { model.toggle(verse.id) } label: {
            HStack(spacing: Spacing.md) {
                Text(verse.citation.displayShort)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isOpen ? Theme.accent : Theme.ink)
                Spacer(minLength: Spacing.sm)
                Text(TimeFormat.elapsed(verse.heardAt))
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
        .contextMenu {
            Button { onFix(verse) } label: { Label("Change Verse", systemImage: "pencil") }
            Button(role: .destructive) { model.remove(verse.id) } label: { Label("Remove Verse", systemImage: "trash") }
        }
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
            } else if model.isActive, !isShort, mode == .verses, !model.caption.isEmpty {
                Text(model.caption)
                    .font(.footnote)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .truncationMode(.head)
                    // It changes several times a second; don't read it aloud.
                    .accessibilityHidden(true)
                    .accessibilityIdentifier(AXID.Listening.caption)
            }
            if model.isActive { markButtons } else { listenButton }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
    }

    private var listenButton: some View {
        Button { Task { await model.start() } } label: {
            Label(model.phase == .stopped ? "Keep Listening" : "Listen", systemImage: "mic.fill")
                .fontWeight(.semibold)
                .frame(maxWidth: 420, minHeight: Spacing.hitTarget)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier(AXID.Listening.toggle)
    }

    /// Big enough to hit without looking away from the speaker.
    private var markButtons: some View {
        HStack(spacing: Spacing.md) {
            Button {
                model.mark()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                ViewThatFits(in: .horizontal) {
                    Label("Mark This Moment", systemImage: "bookmark").fixedSize()
                    Label("Mark", systemImage: "bookmark").fixedSize()
                }
                    .font(.headline)
                    .padding(.horizontal, Spacing.lg)
                    .foregroundStyle(Theme.bg)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: Radius.card))
            }
            .accessibilityLabel("Mark This Moment")
            .accessibilityIdentifier(AXID.Listening.mark)
            Button {
                if let moment = model.mark() { onEdit(moment) }
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.title3)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 64, height: 64)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.card))
            }
            .accessibilityLabel("Mark and write a note")
            .accessibilityIdentifier(AXID.Listening.note)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 520)
        .disabled(model.phase == .starting)
        .opacity(model.phase == .starting ? 0.5 : 1)
    }
}
