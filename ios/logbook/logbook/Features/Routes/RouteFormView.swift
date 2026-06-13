//
//  RouteFormView.swift
//  logbook
//
//  Create a route. Grade options follow the chosen discipline; the grade is
//  kept valid when the discipline changes. Saving goes through the DataStore.
//

import SwiftUI
import SwiftData

struct RouteFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    /// Called with the newly created route, so callers can select it.
    var onCreate: (Route) -> Void = { _ in }

    @State private var name = ""
    @State private var discipline: Discipline = .sport
    @State private var gradeRaw: String = Discipline.sport.gradeOptions.first ?? ""
    @State private var wallAngle: WallAngle?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    TextField("Name (optional)", text: $name)
                    Picker("Discipline", selection: $discipline) {
                        ForEach(Discipline.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .onChange(of: discipline) { _, newValue in
                        if !newValue.isValidGrade(gradeRaw) {
                            gradeRaw = newValue.gradeOptions.first ?? ""
                        }
                    }
                    Picker("Grade", selection: $gradeRaw) {
                        ForEach(discipline.gradeOptions, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section("Wall angle (optional)") {
                    Picker("Angle", selection: $wallAngle) {
                        Text("None").tag(WallAngle?.none)
                        ForEach(WallAngle.allCases, id: \.self) { angle in
                            Text(angle.label).tag(WallAngle?.some(angle))
                        }
                    }
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("New Route")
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
            let route = try dataStore.createRoute(
                name: name,
                discipline: discipline,
                gradeRaw: gradeRaw,
                wallAngle: wallAngle
            )
            onCreate(route)
            dismiss()
        } catch {
            errorMessage = "Could not save route: \(error)"
        }
    }
}

#Preview {
    RouteFormView()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
