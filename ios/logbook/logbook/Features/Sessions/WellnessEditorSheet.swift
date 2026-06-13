//
//  WellnessEditorSheet.swift
//  logbook
//
//  Edit a session's wellness context and optional timing. Ratings are 1–5 or
//  unset; saving funnels through DataStore.updateSession (which validates
//  ratings and rejects end-before-start times).
//

import SwiftUI

struct WellnessEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    let session: ClimbSession

    @State private var fatigue: Int?
    @State private var skin: Int?
    @State private var sleep: Int?
    @State private var warmedUp: Bool
    @State private var notes: String
    @State private var recordTimes: Bool
    @State private var startTime: Date
    @State private var endTime: Date
    @State private var errorMessage: String?

    init(session: ClimbSession) {
        self.session = session
        _fatigue = State(initialValue: session.fatigue)
        _skin = State(initialValue: session.skin)
        _sleep = State(initialValue: session.sleep)
        _warmedUp = State(initialValue: session.warmedUp ?? false)
        _notes = State(initialValue: session.notes ?? "")
        _recordTimes = State(initialValue: session.startTime != nil || session.endTime != nil)
        let defaultStart = session.startTime ?? session.date
        _startTime = State(initialValue: defaultStart)
        _endTime = State(initialValue: session.endTime ?? defaultStart)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Wellness") {
                    ratingPicker("Fatigue", selection: $fatigue)
                    ratingPicker("Skin", selection: $skin)
                    ratingPicker("Sleep", selection: $sleep)
                    Toggle("Warmed up", isOn: $warmedUp)
                }

                Section("Notes") {
                    TextField("How did it go?", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Timing") {
                    Toggle("Record times", isOn: $recordTimes)
                    if recordTimes {
                        DatePicker("Start", selection: $startTime, displayedComponents: .hourAndMinute)
                        DatePicker("End", selection: $endTime, displayedComponents: .hourAndMinute)
                    }
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Session Details")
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

    private func ratingPicker(_ title: String, selection: Binding<Int?>) -> some View {
        Picker(title, selection: selection) {
            Text("—").tag(Int?.none)
            ForEach(1...5, id: \.self) { value in
                Text("\(value)").tag(Int?.some(value))
            }
        }
    }

    private func save() {
        do {
            try dataStore.updateSession(
                session,
                fatigue: fatigue,
                skin: skin,
                sleep: sleep,
                warmedUp: warmedUp,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes,
                startTime: recordTimes ? startTime : nil,
                endTime: recordTimes ? endTime : nil
            )
            dismiss()
        } catch {
            errorMessage = "Could not save: \(error)"
        }
    }
}
