//
//  EditAttemptSheet.swift
//  logbook
//
//  Edit an attempt's result/style, or delete it. All mutations go through the
//  DataStore (which stamps version/updatedAt and tombstones on delete).
//

import SwiftUI

struct EditAttemptSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    let attempt: Attempt

    @State private var result: AttemptResult
    @State private var style: AttemptStyle
    @State private var errorMessage: String?

    init(attempt: Attempt) {
        self.attempt = attempt
        _result = State(initialValue: attempt.result)
        _style = State(initialValue: attempt.style ?? .lead)
    }

    private var isSport: Bool { attempt.route?.discipline == .sport }

    var body: some View {
        NavigationStack {
            Form {
                Section("Result") {
                    Picker("Result", selection: $result) {
                        ForEach(AttemptResult.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if isSport {
                        Picker("Style", selection: $style) {
                            ForEach(AttemptStyle.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section {
                    Button(role: .destructive) { delete() } label: {
                        Label("Delete attempt", systemImage: "trash")
                    }
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Edit Attempt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
        }
    }

    private func save() {
        do {
            try dataStore.updateAttempt(attempt, result: result, style: isSport ? style : nil)
            dismiss()
        } catch {
            errorMessage = "Could not save: \(error)"
        }
    }

    private func delete() {
        do {
            try dataStore.tombstoneAttempt(attempt)
            dismiss()
        } catch {
            errorMessage = "Could not delete: \(error)"
        }
    }
}
