//
//  LogToSessionSheet.swift
//  logbook
//
//  Add a single attempt to an already-existing session (from session detail).
//  Unlike LogAttemptSheet, the session is fixed — no location step.
//

import SwiftUI

struct LogToSessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    let session: ClimbSession

    @State private var selectedRoute: Route?
    @State private var result: AttemptResult = .sent
    @State private var style: AttemptStyle = .lead
    @State private var showingRoutePicker = false
    @State private var errorMessage: String?

    private var isSport: Bool { selectedRoute?.discipline == .sport }

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    Button { showingRoutePicker = true } label: {
                        HStack {
                            Text("Route").foregroundStyle(.primary)
                            Spacer()
                            Text(selectedRoute?.name ?? "Choose")
                                .foregroundStyle(selectedRoute == nil ? .secondary : .primary)
                        }
                    }
                    if let route = selectedRoute {
                        LabeledContent("Grade", value: "\(route.gradeRaw) · \(route.discipline.label)")
                    }
                }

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

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Log Attempt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(selectedRoute == nil)
                }
            }
            .sheet(isPresented: $showingRoutePicker) {
                RoutePickerView(selection: $selectedRoute)
            }
        }
    }

    private func save() {
        guard let route = selectedRoute else { return }
        do {
            try dataStore.logAttempt(route: route, session: session, result: result, style: isSport ? style : nil)
            dismiss()
        } catch {
            errorMessage = "Could not log attempt: \(error)"
        }
    }
}
