//
//  RouteEditSheet.swift
//  logbook
//
//  Edit an existing route. Discipline is fixed (it pins the grade scale); name,
//  grade, wall angle, and location are editable. Saves via DataStore.updateRoute.
//

import SwiftUI

struct RouteEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    let route: Route

    @State private var name: String
    @State private var gradeRaw: String
    @State private var wallAngle: WallAngle?
    @State private var locationName: String
    @State private var errorMessage: String?

    init(route: Route) {
        self.route = route
        _name = State(initialValue: route.name)
        _gradeRaw = State(initialValue: route.gradeRaw)
        _wallAngle = State(initialValue: route.wallAngle)
        _locationName = State(initialValue: route.locationName ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    TextField("Name", text: $name)
                    LabeledContent("Discipline", value: route.discipline.label)
                    Picker("Grade", selection: $gradeRaw) {
                        ForEach(route.discipline.gradeOptions, id: \.self) { Text($0).tag($0) }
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

                Section("Location (optional)") {
                    TextField("Location", text: $locationName)
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Edit Route")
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
            try dataStore.updateRoute(
                route,
                name: name,
                gradeRaw: gradeRaw,
                wallAngle: wallAngle,
                locationName: locationName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : locationName
            )
            dismiss()
        } catch {
            errorMessage = "Could not save: \(error)"
        }
    }
}
