//
//  SessionListView.swift
//  logbook
//
//  Log tab: live sessions newest-first, with per-session attempt/send counts.
//  The toolbar opens the live log-attempt flow.
//

import SwiftUI
import SwiftData

struct SessionListView: View {
    @State private var showingLog = false

    @Query(filter: #Predicate<ClimbSession> { $0.deletedAt == nil },
           sort: \ClimbSession.date, order: .reverse)
    private var sessions: [ClimbSession]

    var body: some View {
        NavigationStack {
            List(sessions) { session in
                NavigationLink {
                    SessionDetailView(session: session)
                } label: {
                    SessionRow(session: session)
                }
            }
            .overlay {
                if sessions.isEmpty {
                    ContentUnavailableView(
                        "No sessions yet",
                        systemImage: "list.bullet.rectangle",
                        description: Text("Log an attempt to start today's session.")
                    )
                }
            }
            .navigationTitle("Log")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingLog = true } label: {
                        Label("Log attempt", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingLog) {
                LogAttemptSheet()
            }
        }
    }
}

struct SessionRow: View {
    let session: ClimbSession

    private var liveAttempts: [Attempt] {
        session.attempts.filter(\.isLive)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(session.locationName)
                .font(.headline)
                .fontDesign(.rounded)
            HStack(spacing: 12) {
                Text(session.date, style: .date)
                Text(session.locationType.label)
                Spacer()
                Text("\(liveAttempts.count) attempts")
                Text("\(liveAttempts.filter(\.isSend).count) sends")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SessionListView()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
