//
//  SessionDetailView.swift
//  logbook
//
//  One session: a wellness summary plus its live attempts grouped by route.
//  Swipe to delete or repeat an attempt; tap to edit. Add more via the toolbar.
//

import SwiftUI
import SwiftData

struct SessionDetailView: View {
    @Environment(AppDataStore.self) private var dataStore

    let session: ClimbSession

    @State private var showingAdd = false
    @State private var showingBatch = false
    @State private var showingWellness = false
    @State private var editingAttempt: Attempt?
    @State private var errorMessage: String?

    private var liveAttempts: [Attempt] {
        session.attempts.filter(\.isLive)
    }

    /// Attempts grouped by route, route order stable by name, attempts by index.
    private var groups: [(route: Route, attempts: [Attempt])] {
        Dictionary(grouping: liveAttempts) { $0.route }
            .compactMap { route, attempts in
                route.map { (route: $0, attempts: attempts.sorted { $0.orderIndex < $1.orderIndex }) }
            }
            .sorted { $0.route.name < $1.route.name }
    }

    var body: some View {
        List {
            Section("Session") {
                LabeledContent("Date", value: session.date.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Location", value: "\(session.locationName) · \(session.locationType.label)")
                WellnessSummary(session: session)
                Button {
                    showingWellness = true
                } label: {
                    Label("Edit wellness & timing", systemImage: "square.and.pencil")
                }
            }

            if groups.isEmpty {
                Section {
                    Text("No attempts logged yet.")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(groups, id: \.route.id) { group in
                Section {
                    ForEach(group.attempts) { attempt in
                        AttemptRow(attempt: attempt)
                            .contentShape(Rectangle())
                            .onTapGesture { editingAttempt = attempt }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    perform { try dataStore.tombstoneAttempt(attempt) }
                                } label: { Label("Delete", systemImage: "trash") }
                                Button {
                                    perform { try dataStore.repeatAttempt(attempt) }
                                } label: { Label("Repeat", systemImage: "arrow.clockwise") }
                                .tint(.blue)
                            }
                    }
                } header: {
                    RouteGroupHeader(route: group.route)
                }
            }
        }
        .navigationTitle(session.locationName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showingAdd = true } label: {
                        Label("Log attempt", systemImage: "plus")
                    }
                    Button { showingBatch = true } label: {
                        Label("Batch entry", systemImage: "square.stack.3d.up")
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            LogToSessionSheet(session: session)
        }
        .sheet(isPresented: $showingBatch) {
            BatchEntrySheet(session: session)
        }
        .sheet(isPresented: $showingWellness) {
            WellnessEditorSheet(session: session)
        }
        .sheet(item: $editingAttempt) { attempt in
            EditAttemptSheet(attempt: attempt)
        }
        .alert("Something went wrong", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func perform(_ action: () throws -> Void) {
        do { try action() } catch { errorMessage = "\(error)" }
    }
}

/// Section header for a route's attempts within a session: name, grade, and the
/// route's overall derived status (across all sessions).
private struct RouteGroupHeader: View {
    let route: Route

    var body: some View {
        HStack(spacing: 8) {
            GradePill(grade: route.gradeRaw)
            Text(route.name)
                .fontDesign(.rounded)
            Spacer()
            Text(AscentDerivation.status(route.attempts).label)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .textCase(nil)
    }
}

/// Compact wellness readout; shows only the fields that were recorded.
private struct WellnessSummary: View {
    let session: ClimbSession

    var body: some View {
        if hasAny {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 12) {
                    if let f = session.fatigue { rating("Fatigue", f) }
                    if let s = session.skin { rating("Skin", s) }
                    if let sl = session.sleep { rating("Sleep", sl) }
                    if session.warmedUp == true {
                        Label("Warmed up", systemImage: "checkmark")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if let notes = session.notes, !notes.isEmpty {
                    Text(notes).font(.callout)
                }
            }
        } else {
            Text("No wellness recorded")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var hasAny: Bool {
        session.fatigue != nil || session.skin != nil || session.sleep != nil
            || session.warmedUp != nil || (session.notes?.isEmpty == false)
    }

    private func rating(_ label: String, _ value: Int) -> some View {
        Text("\(label) \(value)/5")
    }
}

#Preview {
    NavigationStack {
        if let session = try? SampleData.previewStore.context.fetch(
            FetchDescriptor<ClimbSession>()
        ).first {
            SessionDetailView(session: session)
        }
    }
    .modelContainer(SampleData.previewContainer)
    .environment(SampleData.previewStore)
}
