//
//  NoteSheet.swift
//  Recito
//
//  Write or change the note on a marked moment, with what was being said.
//

import SwiftUI

struct NoteSheet: View {
    let moment: HeardTalk.Moment
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(moment: HeardTalk.Moment, onSave: @escaping (String) -> Void) {
        self.moment = moment
        self.onSave = onSave
        _text = State(initialValue: moment.note)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Write a note", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                        .focused($isFocused)
                        .accessibilityIdentifier(AXID.Heard.noteField)
                }
                if !moment.quote.isEmpty {
                    Section("Heard at \(TimeFormat.elapsed(moment.time))") {
                        Text(moment.quote).foregroundStyle(Theme.ink2)
                    }
                }
            }
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .pinnedNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(text.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .accessibilityIdentifier(AXID.Heard.noteSave)
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium, .large])
    }
}
