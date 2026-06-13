//
//  RouteDetailView.swift
//  logbook
//
//  A route's project page: derived status, attempts to first send, and the full
//  attempt history grouped by session in climbing order. Edit or delete from
//  the toolbar (delete tombstones the route and its attempts).
//

import SwiftUI

struct RouteDetailView: View {
    @Environment(AppDataStore.self) private var dataStore
    @Environment(\.dismiss) private var dismiss

    let route: Route

    @State private var showingEdit = false
    @State private var showingDeleteConfirm = false
    @State private var errorMessage: String?

    private var liveAttempts: [Attempt] {
        route.attempts.filter(\.isLive)
    }

    /// Attempt history grouped by session, oldest session first.
    private var history: [(session: ClimbSession, attempts: [Attempt])] {
        Dictionary(grouping: liveAttempts) { $0.session }
            .compactMap { session, attempts in
                session.map { (session: $0, attempts: attempts.sorted { $0.orderIndex < $1.orderIndex }) }
            }
            .sorted { $0.session.date < $1.session.date }
    }

    private var status: RouteStatus { AscentDerivation.status(route.attempts) }

    var body: some View {
        List {
            Section("Overview") {
                LabeledContent("Grade") { GradePill(grade: route.gradeRaw) }
                LabeledContent("Discipline", value: route.discipline.label)
                if let angle = route.wallAngle {
                    LabeledContent("Wall angle", value: angle.label)
                }
                if let location = route.locationName, !location.isEmpty {
                    LabeledContent("Location", value: location)
                }
                LabeledContent("Status", value: status.label)
                LabeledContent("Attempts", value: "\(liveAttempts.count)")
                if let toSend = AscentDerivation.attemptsToFirstSend(route.attempts) {
                    LabeledContent("Attempts to first send", value: "\(toSend)")
                }
            }

            if history.isEmpty {
                Section {
                    Text("No attempts logged yet.")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(history, id: \.session.id) { entry in
                Section {
                    ForEach(entry.attempts) { attempt in
                        AttemptRow(attempt: attempt)
                    }
                } header: {
                    Text(entry.session.date.formatted(date: .abbreviated, time: .omitted))
                }
            }
        }
        .navigationTitle(route.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showingEdit = true } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button(role: .destructive) { showingDeleteConfirm = true } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showingEdit) {
            RouteEditSheet(route: route)
        }
        .confirmationDialog("Delete this route?", isPresented: $showingDeleteConfirm, titleVisibility: .visible) {
            Button("Delete route and its attempts", role: .destructive) { delete() }
        } message: {
            Text("This also removes its logged attempts.")
        }
        .alert("Something went wrong", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func delete() {
        do {
            try dataStore.tombstoneRoute(route)
            dismiss()
        } catch {
            errorMessage = "\(error)"
        }
    }
}
