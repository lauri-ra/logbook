//
//  StatsView.swift
//  logbook
//
//  Stats tab: discipline toggle + headline numbers computed live from all live
//  attempts via the pure StatsCalculator. Swift Charts arrive in Phase 6.
//

import SwiftUI
import SwiftData

struct StatsView: View {
    @State private var discipline: Discipline = .sport

    @Query(filter: #Predicate<Attempt> { $0.deletedAt == nil })
    private var attempts: [Attempt]

    private var stats: Stats {
        StatsCalculator.compute(attempts: attempts, discipline: discipline)
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Discipline", selection: $discipline) {
                    ForEach(Discipline.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                Section("Headline") {
                    LabeledContent("Attempts", value: "\(stats.totalAttempts)")
                    LabeledContent("Sends", value: "\(stats.totalSends)")
                    LabeledContent("Send rate",
                                   value: stats.sendRate.formatted(.percent.precision(.fractionLength(0))))
                    LabeledContent("Hardest send", value: stats.hardestSend ?? "—")
                    LabeledContent("Hardest flash", value: stats.hardestFlash ?? "—")
                }

                if stats.totalAttempts == 0 {
                    ContentUnavailableView(
                        "No data yet",
                        systemImage: "chart.bar",
                        description: Text("Log some \(discipline.label.lowercased()) attempts to see stats.")
                    )
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Stats")
        }
    }
}

#Preview {
    StatsView()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
