//
//  TalkDetailsSheet.swift
//  Recito
//
//  Title, speaker, congregation and notes for a heard talk.
//

import SwiftUI

struct TalkDetailsSheet: View {
    /// Shown in the empty title field; what the talk is called without one.
    let defaultTitle: String
    let onSave: (HeardTalk.Details) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var details: HeardTalk.Details

    init(details: HeardTalk.Details, defaultTitle: String, onSave: @escaping (HeardTalk.Details) -> Void) {
        self.defaultTitle = defaultTitle
        self.onSave = onSave
        _details = State(initialValue: details)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField(defaultTitle, text: $details.title)
                        .accessibilityLabel("Title")
                        .accessibilityIdentifier(AXID.Heard.detailsTitle)
                }
                Section("Speaker") {
                    TextField("Name", text: $details.speaker)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .accessibilityLabel("Speaker")
                        .accessibilityIdentifier(AXID.Heard.detailsSpeaker)
                }
                Section("Congregation") {
                    TextField("Name", text: $details.congregation)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .accessibilityLabel("Congregation")
                        .accessibilityIdentifier(AXID.Heard.detailsCongregation)
                }
                Section("Notes") {
                    TextField("Theme, event, anything else", text: $details.notes, axis: .vertical)
                        .lineLimit(3...8)
                        .accessibilityLabel("Notes")
                        .accessibilityIdentifier(AXID.Heard.detailsNotes)
                }
            }
            .navigationTitle("Talk Details")
            .navigationBarTitleDisplayMode(.inline)
            .pinnedNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(details)
                        dismiss()
                    }
                    .accessibilityIdentifier(AXID.Heard.detailsSave)
                }
            }
        }
    }
}
