//
//  StatsView.swift
//  logbook
//
//  Stats tab: discipline toggle, headline numbers, and Swift Charts (weekly
//  attempt volume + hardest-send trend), all computed live from live attempts
//  via the pure StatsCalculator.
//

import SwiftUI
import SwiftData
import Charts

struct StatsView: View {
    @State private var discipline: Discipline = .sport

    @Query(filter: #Predicate<Attempt> { $0.deletedAt == nil })
    private var attempts: [Attempt]

    private var stats: Stats {
        StatsCalculator.compute(attempts: attempts, discipline: discipline)
    }

    /// Ordered grade ladder for the selected discipline; the trend chart plots a
    /// grade's ladder index so the axis is ordinal.
    private var gradeOptions: [String] { discipline.gradeOptions }
    private func gradeIndex(_ raw: String) -> Int { gradeOptions.firstIndex(of: raw) ?? 0 }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Discipline", selection: $discipline) {
                    ForEach(Discipline.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                if stats.totalAttempts == 0 {
                    ContentUnavailableView(
                        "No data yet",
                        systemImage: "chart.bar",
                        description: Text("Log some \(discipline.label.lowercased()) attempts to see stats.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    headline
                    weeklyVolumeChart
                    gradeTrendChart
                }
            }
            .navigationTitle("Stats")
        }
    }

    private var headline: some View {
        Section("Headline") {
            LabeledContent("Attempts") { Text("\(stats.totalAttempts)").statValue() }
            LabeledContent("Sends") { Text("\(stats.totalSends)").statValue() }
            LabeledContent("Send rate") {
                Text(stats.sendRate.formatted(.percent.precision(.fractionLength(0)))).statValue()
            }
            LabeledContent("Hardest send") { Text(stats.hardestSend ?? "—").statValue() }
            LabeledContent("Hardest flash") { Text(stats.hardestFlash ?? "—").statValue() }
        }
    }

    private var weeklyVolumeChart: some View {
        Section("Weekly volume") {
            Chart(stats.weeklyVolume) { point in
                BarMark(
                    x: .value("Week", point.weekStart, unit: .weekOfYear),
                    y: .value("Attempts", point.count)
                )
                .foregroundStyle(Color.accentColor)
            }
            .frame(height: 200)
        }
    }

    @ViewBuilder
    private var gradeTrendChart: some View {
        if !stats.maxGradeTrend.isEmpty {
            let indices = Set(stats.maxGradeTrend.map { gradeIndex($0.hardestSendGrade) }).sorted()
            Section("Hardest send by week") {
                Chart(stats.maxGradeTrend) { point in
                    let y = gradeIndex(point.hardestSendGrade)
                    LineMark(
                        x: .value("Week", point.weekStart, unit: .weekOfYear),
                        y: .value("Grade", y)
                    )
                    .foregroundStyle(Color.clay)
                    PointMark(
                        x: .value("Week", point.weekStart, unit: .weekOfYear),
                        y: .value("Grade", y)
                    )
                    .foregroundStyle(Color.clay)
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: indices) { value in
                        AxisGridLine()
                        if let index = value.as(Int.self), gradeOptions.indices.contains(index) {
                            AxisValueLabel { Text(gradeOptions[index]) }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
    }
}

#Preview {
    StatsView()
        .modelContainer(SampleData.previewContainer)
        .environment(SampleData.previewStore)
}
