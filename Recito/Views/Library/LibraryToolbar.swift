//
//  LibraryToolbar.swift
//  Recito
//
//  Home toolbar: Text & Display, and "Show Hidden" in the overflow. On iOS 26
//  and earlier an explicit "More" menu holds the toggle, since iOS 16's iPhone
//  navigation bar has no reliable automatic overflow. ToolbarContentBuilder
//  can't branch on #available below iOS 17.5, hence two toolbar structs.
//

import SwiftUI

struct LibraryToolbarModifier: ViewModifier {
    @Binding var showsHidden: Bool
    let onTextDisplay: () -> Void

    func body(content: Content) -> some View {
        let buttons = LibraryToolbarButtons(showsHidden: $showsHidden, onTextDisplay: onTextDisplay)
        if #available(iOS 27.0, *) {
            content.toolbar { SystemOverflowToolbar(buttons: buttons) }
        } else {
            content.toolbar { LegacyLibraryToolbar(buttons: buttons) }
        }
    }
}

extension View {
    func libraryToolbar(showsHidden: Binding<Bool>, onTextDisplay: @escaping () -> Void) -> some View {
        modifier(LibraryToolbarModifier(showsHidden: showsHidden, onTextDisplay: onTextDisplay))
    }
}

/// The individual controls, shared by both toolbar variants.
struct LibraryToolbarButtons {
    @Binding var showsHidden: Bool
    let onTextDisplay: () -> Void

    var textDisplayButton: some View {
        Button(action: onTextDisplay) {
            Label("Text & Display", systemImage: "textformat.size")
        }
        .accessibilityIdentifier(AXID.Library.settingsButton)
    }

    var showHiddenToggle: some View {
        Toggle(isOn: $showsHidden) {
            Label("Show Hidden", systemImage: "eye")
        }
        .accessibilityIdentifier(AXID.Library.showHiddenToggle)
    }
}

@available(iOS 27.0, *)
private struct SystemOverflowToolbar: ToolbarContent {
    let buttons: LibraryToolbarButtons

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) { buttons.textDisplayButton }
        ToolbarItemGroup(placement: .secondaryAction) { buttons.showHiddenToggle }
            .visibilityPriority(.low)
    }
}

private struct LegacyLibraryToolbar: ToolbarContent {
    let buttons: LibraryToolbarButtons

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            buttons.textDisplayButton
            Menu {
                buttons.showHiddenToggle
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier(AXID.Library.overflowMenu)
        }
    }
}
