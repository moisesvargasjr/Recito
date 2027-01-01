//
//  ReaderOverlays.swift
//  Recito
//
//  In-content overlays shared by both readers: the pace bar (top), and at the
//  bottom the listening indicator, the scripture-hold note, the Resume pill
//  and the cue chip (bottom-trailing), each on a backdrop that keeps the
//  script from running underneath. Positions come from the region's
//  stable safe-area insets, so hiding the bars never moves them.
//

import SwiftUI

struct ReaderOverlays: View {
    @ObservedObject var vm: ReaderViewModel
    let viewport: ReaderViewport
    /// False in tabletop, where the transport panel shows pace and cue.
    let showsPaceAndCue: Bool
    let onOpenScripture: (ScriptureCitation) -> Void

    @Environment(\.colorScheme) private var colorScheme

    /// Wide enough for the pills and the cue chip to share a row.
    private static let singleRowMinWidth: CGFloat = 620
    private static let fadeHeight: CGFloat = 28
    /// Bottom insets taller than this hold the play controls.
    private static let barMinInset: CGFloat = 60
    /// From the top of that inset to the bottom edge of the controls.
    private static let barDepth: CGFloat = 55
    /// Kept clear in the middle for the controls.
    private static let barWidth: CGFloat = 190

    private var insets: EdgeInsets { viewport.insets }

    var body: some View {
        VStack(spacing: 0) {
            top
            Spacer(minLength: 0)
            if showsBottom {
                bottom
            } else if !showsPaceAndCue {
                fade(toward: .bottom) // the script ends at the hinge
            }
        }
    }

    // MARK: - Edges

    // The script scrolls under both edges. Each has a solid backdrop with a
    // soft edge, so words never show through or around the controls. The
    // backdrops ignore touches: tapping there still toggles the bars.

    private var top: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: insets.top)
            if showsPaceAndCue {
                PaceBarView(pace: vm.pace)
                    .padding(.leading, insets.leading)
                    .padding(.trailing, insets.trailing)
            }
        }
        .background(Theme.bg.allowsHitTesting(false))
        .overlay(alignment: .bottom) { fade(toward: .top).offset(y: Self.fadeHeight) }
    }

    private var bottom: some View {
        bottomStack
            .padding(.leading, insets.leading + Spacing.lg)
            .padding(.trailing, insets.trailing + Spacing.lg)
            .padding(.top, hasBottomItems && !sharesBarRow ? Spacing.sm : 0)
            .frame(minHeight: sharesBarRow ? insets.bottom : 0, alignment: .bottom)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity)
            .background(Theme.bg.allowsHitTesting(false))
            .overlay(alignment: .top) { fade(toward: .bottom).offset(y: -Self.fadeHeight) }
            .transition(.opacity)
    }

    /// Solid at the `edge` side, clear at the other.
    private func fade(toward edge: UnitPoint) -> some View {
        LinearGradient(
            colors: [Theme.bg, Theme.bg.opacity(0)],
            startPoint: edge, endPoint: edge == .top ? .bottom : .top
        )
        .frame(height: Self.fadeHeight)
        .allowsHitTesting(false)
    }

    /// With the bars hidden and nothing to show, the script gets the room.
    private var showsBottom: Bool { hasBottomItems || (vm.chromeVisible && showsPaceAndCue) }
    private var hasBottomItems: Bool { hasPills || cue != nil }

    private var isWide: Bool {
        viewport.size.width - insets.leading - insets.trailing >= Self.singleRowMinWidth
    }

    /// With width to spare, the pills and chip sit either side of the play
    /// controls instead of taking another row from the script.
    private var sharesBarRow: Bool { isWide && insets.bottom > Self.barMinInset }

    private var bottomPadding: CGFloat {
        if sharesBarRow { return insets.bottom - Self.barDepth }
        return insets.bottom + (hasBottomItems ? Spacing.lg : 0)
    }

    // MARK: - Bottom items

    private var hasPills: Bool {
        vm.voiceFollowActive || showsHoldNote || (vm.showsResume && showsPaceAndCue)
    }

    /// The next scripture, unless it's the one already open.
    private var cue: ScriptureCitation? {
        guard showsPaceAndCue, let next = vm.upcomingCitation, next.id != vm.presentedCitation?.id else { return nil }
        return next
    }

    @ViewBuilder private var bottomStack: some View {
        if sharesBarRow {
            HStack(spacing: 0) {
                HStack(spacing: Spacing.sm) { pills }.frame(maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(width: Self.barWidth, height: 1)
                cueChip.frame(maxWidth: .infinity, alignment: .trailing)
            }
        } else if isWide {
            ZStack {
                pillStack
                HStack {
                    Spacer(minLength: 0)
                    cueChip
                }
            }
        } else {
            VStack(alignment: .trailing, spacing: Spacing.sm) {
                if hasPills { pillStack }
                HStack {
                    Spacer(minLength: 0)
                    cueChip
                }
            }
        }
    }

    private var pillStack: some View {
        VStack(spacing: Spacing.sm) { pills }.frame(maxWidth: .infinity)
    }

    @ViewBuilder private var pills: some View {
        if vm.voiceFollowActive { ListeningIndicator(level: vm.audioLevel) }
        if showsHoldNote { holdNote }
        // In tabletop the transport panel carries Resume instead.
        if vm.showsResume && showsPaceAndCue { resumePill }
    }

    @ViewBuilder private var cueChip: some View {
        if let cue {
            CueChip(citation: cue, forceExpanded: vm.cueShouldExpand) { onOpenScripture(cue) }
        }
    }

    private var showsHoldNote: Bool {
        vm.isHoldingForScripture && !vm.showsResume && vm.presentedCitation == nil
    }

    private var holdNote: some View {
        Label("Reading scripture — tap play to continue", systemImage: "book")
            .fixedSize(horizontal: false, vertical: true)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(Theme.accentSoft(colorScheme), in: Capsule())
            .accessibilityIdentifier(AXID.Reader.scriptureHold)
    }

    private var resumePill: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { vm.resumeAfterVerse() }
        } label: {
            Label("Resume", systemImage: "play.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, Spacing.xl)
                .frame(minHeight: Spacing.hitTarget)
                .background(Theme.accent, in: Capsule())
                .floatShadow()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Continues from where you paused")
        .accessibilityIdentifier(AXID.Reader.resume)
    }
}

/// Live "listening" bars that keep moving while voice-follow is active and
/// grow with the mic level.
struct ListeningIndicator: View {
    let level: Float
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: 3, height: barHeight(i, t))
                }
                Text("Listening…")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(Theme.accentSoft(colorScheme), in: Capsule())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Listening")
        .accessibilityIdentifier(AXID.Reader.listening)
    }

    private func barHeight(_ index: Int, _ t: Double) -> CGFloat {
        let wave = (sin(t * 7 + Double(index) * 0.9) + 1) / 2
        let floor = Double(max(level, 0.2))
        return 6 + CGFloat(wave * floor * 20)
    }
}

/// Voice status that needs attention (model download, errors).
struct VoiceStatusPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(Theme.surface, in: Capsule())
            .cardShadow()
            .accessibilityIdentifier(AXID.Reader.voiceStatus)
    }
}

/// Shown while previewing elsewhere: returns to the live spot.
struct BackToCurrentButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Back to current", systemImage: "arrow.down.to.line")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, Spacing.lg)
                .frame(minHeight: Spacing.hitTarget)
                .background(Theme.accent, in: Capsule())
                .floatShadow()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AXID.Reader.backToCurrent)
    }
}
