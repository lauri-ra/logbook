//
//  RoutePickerView.swift
//  logbook
//
//  Pick an existing route, or create a new one. Selecting a route binds it and
//  dismisses. Only live routes are listed.
//

import SwiftUI
import SwiftData

struct RoutePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: Route?

    @State private var showingNewRoute = false

    @Query(filter: #Predicate<Route> { $0.deletedAt == nil }, sort: \Route.name)
    private var routes: [Route]

    var body: some View {
        NavigationStack {
            List(routes) { route in
                Button {
                    selection = route
                    dismiss()
                } label: {
                    RouteRow(route: route)
                }
                .buttonStyle(.plain)
            }
            .overlay {
                if routes.isEmpty {
                    ContentUnavailableView(
                        "No routes yet",
                        systemImage: "figure.climbing",
                        description: Text("Create a route to log attempts on it.")
                    )
                }
            }
            .navigationTitle("Choose Route")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNewRoute = true } label: {
                        Label("New Route", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewRoute) {
                RouteFormView { route in
                    selection = route
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    RoutePickerView(selection: .constant(nil))
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
