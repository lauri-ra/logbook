//
//  RouteListView.swift
//  logbook
//
//  Routes tab: every live route with its derived status. Create from the
//  toolbar. (Search/filter and route detail arrive in Phase 6.)
//

import SwiftUI
import SwiftData

struct RouteListView: View {
    @State private var showingNewRoute = false

    @Query(filter: #Predicate<Route> { $0.deletedAt == nil }, sort: \Route.name)
    private var routes: [Route]

    var body: some View {
        NavigationStack {
            List(routes) { route in
                RouteRow(route: route)
            }
            .overlay {
                if routes.isEmpty {
                    ContentUnavailableView(
                        "No routes yet",
                        systemImage: "figure.climbing",
                        description: Text("Tap + to create your first route.")
                    )
                }
            }
            .navigationTitle("Routes")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNewRoute = true } label: {
                        Label("New Route", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewRoute) {
                RouteFormView()
            }
        }
    }
}

#Preview {
    RouteListView()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
