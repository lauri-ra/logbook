//
//  RouteListView.swift
//  logbook
//
//  Routes tab: every live route with its derived status. Search by name and
//  filter by discipline. Create from the toolbar.
//

import SwiftUI
import SwiftData

struct RouteListView: View {
    @State private var showingNewRoute = false
    @State private var searchText = ""
    @State private var disciplineFilter: Discipline?

    @Query(filter: #Predicate<Route> { $0.deletedAt == nil }, sort: \Route.name)
    private var routes: [Route]

    private var filtered: [Route] {
        routes.filter { route in
            (disciplineFilter == nil || route.discipline == disciplineFilter)
                && (searchText.isEmpty || route.name.localizedStandardContains(searchText))
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { route in
                NavigationLink {
                    RouteDetailView(route: route)
                } label: {
                    RouteRow(route: route)
                }
            }
            .overlay {
                if routes.isEmpty {
                    ContentUnavailableView(
                        "No routes yet",
                        systemImage: "figure.climbing",
                        description: Text("Tap + to create your first route.")
                    )
                } else if filtered.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .navigationTitle("Routes")
            .searchable(text: $searchText, prompt: "Search routes")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Discipline", selection: $disciplineFilter) {
                            Text("All").tag(Discipline?.none)
                            ForEach(Discipline.allCases, id: \.self) { discipline in
                                Text(discipline.label).tag(Discipline?.some(discipline))
                            }
                        }
                    } label: {
                        Label("Filter", systemImage: disciplineFilter == nil
                              ? "line.3.horizontal.decrease.circle"
                              : "line.3.horizontal.decrease.circle.fill")
                    }
                }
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
