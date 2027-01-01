//
//  HomeDoors.swift
//  Recito
//
//  The two things Recito does, side by side: follow someone else's talk, or
//  give your own.
//

import SwiftUI

struct HomeDoors: View {
    let columns: HomeColumns
    let continueTalk: Talk?
    let onListen: () -> Void
    let onOpen: (Talk) -> Void
    let onImport: () -> Void
    let onShowMine: () -> Void

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Side by side, large accessibility text would break mid-word.
        let items = dynamicTypeSize.isAccessibilitySize ? [GridItem(.flexible())] : columns.pair
        LazyVGrid(columns: items, spacing: Spacing.md) {
            Button(action: onListen) {
                door("Listen", "Follow a talk and keep notes", symbol: "waveform", isPrimary: true)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Listen")
            .accessibilityHint("Follow a talk and keep notes")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(AXID.Listening.open)

            Menu {
                if let continueTalk {
                    Button { onOpen(continueTalk) } label: {
                        Label("Continue “\(continueTalk.title)”", systemImage: "play")
                    }
                }
                Button(action: onShowMine) { Label("My Talks", systemImage: "list.bullet") }
                Button(action: onImport) { Label("Import or Paste", systemImage: "plus") }
                    .accessibilityIdentifier(AXID.Library.importButton)
            } label: {
                door("Speak", "Read from your script or outline", symbol: "text.alignleft", isPrimary: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Speak")
            .accessibilityHint("Open or import a talk of yours")
            .accessibilityIdentifier(AXID.Library.speakButton)
        }
    }

    private func door(_ title: String, _ subtitle: String, symbol: String, isPrimary: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .semibold))
                .frame(height: 36)
            Spacer(minLength: Spacing.sm)
            Text(title)
                .font(.title2.bold())
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(isPrimary ? Color.white : Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(isPrimary ? Color.white : Theme.ink)
        .padding(Spacing.lg)
        .frame(
            maxWidth: .infinity, minHeight: verticalSizeClass == .compact ? 120 : 160,
            maxHeight: .infinity, alignment: .topLeading
        )
        .background(isPrimary ? Theme.door : Theme.surface, in: RoundedRectangle(cornerRadius: Radius.card))
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}
