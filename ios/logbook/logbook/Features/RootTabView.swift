//
//  RootTabView.swift
//  logbook
//
//  The app's root: three tabs — Log, Routes, Stats.
//

import SwiftUI
import SwiftData

struct RootTabView: View {
    var body: some View {
        TabView {
            SessionListView()
                .tabItem { Label("Log", systemImage: "list.bullet.rectangle") }
            RouteListView()
                .tabItem { Label("Routes", systemImage: "figure.climbing") }
            StatsView()
                .tabItem { Label("Stats", systemImage: "chart.bar") }
        }
    }
}

#Preview {
    RootTabView()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
