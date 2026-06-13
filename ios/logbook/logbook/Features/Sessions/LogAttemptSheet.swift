//
//  LogAttemptSheet.swift
//  logbook
//
//  The core logging flow: choose location → route → result → save. The session
//  is auto-created or reused for today + location via DataStore.sessionForToday.
//  Location defaults to the most recent session.
//

import SwiftUI
import SwiftData

struct LogAttemptSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    @State private var locationType: LocationType = .indoor
    @State private var locationName = ""
    @State private var selectedRoute: Route?
    @State private var result: AttemptResult = .sent
    @State private var style: AttemptStyle = .lead
    @State private var showingRoutePicker = false
    @State private var errorMessage: String?

    /// Most recent session, used only to default the location fields.
    @Query(filter: #Predicate<ClimbSession> { $0.deletedAt == nil },
           sort: \ClimbSession.date, order: .reverse)
    private var sessions: [ClimbSession]

    private var isSport: Bool { selectedRoute?.discipline == .sport }

    private var canSave: Bool {
        selectedRoute != nil && !locationName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Location") {
                    Picker("Type", selection: $locationType) {
                        ForEach(LocationType.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Location name", text: $locationName)
                }

                Section("Route") {
                    Button { showingRoutePicker = true } label: {
                        HStack {
                            Text("Route")
                                .foregroundStyle(.primary)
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
                    Button("Save") { save() }.disabled(!canSave)
                }
            }
            .sheet(isPresented: $showingRoutePicker) {
                RoutePickerView(selection: $selectedRoute)
            }
            .onAppear {
                if locationName.isEmpty, let last = sessions.first {
                    locationName = last.locationName
                    locationType = last.locationType
                }
            }
        }
    }

    private func save() {
        guard let route = selectedRoute else { return }
        do {
            let session = try dataStore.sessionForToday(
                locationType: locationType,
                locationName: locationName
            )
            try dataStore.logAttempt(
                route: route,
                session: session,
                result: result,
                style: isSport ? style : nil
            )
            dismiss()
        } catch {
            errorMessage = "Could not log attempt: \(error)"
        }
    }
}

#Preview {
    LogAttemptSheet()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
