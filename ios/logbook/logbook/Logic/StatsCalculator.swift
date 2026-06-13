//
//  StatsCalculator.swift
//  logbook
//
//  Pure, discipline-scoped stats over attempt history: headline numbers plus
//  chart series for the Stats tab. Consumes plain attempt arrays (with their
//  route/session relationships) and never touches SwiftUI or the ModelContext.
//
//  Everything is scoped to one discipline and to live attempts on live routes,
//  so the Stats tab's discipline toggle just recomputes with a different scope.
//

import Foundation

/// One bar of weekly activity: how many attempts fell in a calendar week.
nonisolated struct WeeklyCount: Identifiable, Sendable, Equatable {
    var weekStart: Date
    var count: Int
    var id: Date { weekStart }
}

/// One point of the max-grade trend: the hardest grade *sent* in a given week.
nonisolated struct GradeTrendPoint: Identifiable, Sendable, Equatable {
    var weekStart: Date
    var hardestSendGrade: String
    var id: Date { weekStart }
}

/// Computed headline numbers and chart series for one discipline.
nonisolated struct Stats: Sendable, Equatable {
    var discipline: Discipline
    var totalAttempts: Int
    var totalSends: Int
    /// Sends / attempts, in 0...1. Zero when there are no attempts.
    var sendRate: Double
    /// Hardest grade with at least one send (raw scale string), or nil.
    var hardestSend: String?
    /// Hardest grade flashed/onsighted (first-attempt send), or nil.
    var hardestFlash: String?
    /// Attempt volume per calendar week, ascending by week.
    var weeklyVolume: [WeeklyCount]
    /// Hardest send per week (weeks with at least one send), ascending by week.
    var maxGradeTrend: [GradeTrendPoint]

    static func empty(_ discipline: Discipline) -> Stats {
        Stats(
            discipline: discipline,
            totalAttempts: 0,
            totalSends: 0,
            sendRate: 0,
            hardestSend: nil,
            hardestFlash: nil,
            weeklyVolume: [],
            maxGradeTrend: []
        )
    }
}

@MainActor
enum StatsCalculator {

    /// Compute stats for one discipline from a flat list of attempts. Filters to
    /// live attempts on live routes of the given discipline; the calendar drives
    /// weekly bucketing.
    static func compute(
        attempts: [Attempt],
        discipline: Discipline,
        calendar: Calendar = .current
    ) -> Stats {
        let scoped = attempts.filter { attempt in
            attempt.isLive
                && (attempt.route?.isLive ?? false)
                && attempt.route?.discipline == discipline
        }
        guard !scoped.isEmpty else { return .empty(discipline) }

        let sends = scoped.filter(\.isSend)
        let total = scoped.count
        let sendRate = Double(sends.count) / Double(total)

        let hardestSend = hardestGrade(sends.compactMap { $0.route?.gradeRaw }, discipline: discipline)
        let hardestFlash = hardestGrade(flashGrades(scoped), discipline: discipline)

        return Stats(
            discipline: discipline,
            totalAttempts: total,
            totalSends: sends.count,
            sendRate: sendRate,
            hardestSend: hardestSend,
            hardestFlash: hardestFlash,
            weeklyVolume: weeklyVolume(scoped, calendar: calendar),
            maxGradeTrend: maxGradeTrend(sends, discipline: discipline, calendar: calendar)
        )
    }

    // MARK: - Helpers

    /// Grades of routes whose first send was a flash/onsight.
    private static func flashGrades(_ attempts: [Attempt]) -> [String] {
        let byRoute = Dictionary(grouping: attempts) { $0.route?.id }
        return byRoute.compactMap { _, routeAttempts -> String? in
            guard AscentDerivation.ascentStyle(routeAttempts) == .flashOnsight else { return nil }
            return routeAttempts.first?.route?.gradeRaw
        }
    }

    private static func weeklyVolume(_ attempts: [Attempt], calendar: Calendar) -> [WeeklyCount] {
        let grouped = Dictionary(grouping: attempts) { weekStart(of: $0, calendar: calendar) }
        return grouped
            .compactMap { week, items in week.map { WeeklyCount(weekStart: $0, count: items.count) } }
            .sorted { $0.weekStart < $1.weekStart }
    }

    private static func maxGradeTrend(
        _ sends: [Attempt],
        discipline: Discipline,
        calendar: Calendar
    ) -> [GradeTrendPoint] {
        let byWeek = Dictionary(grouping: sends) { weekStart(of: $0, calendar: calendar) }
        return byWeek
            .compactMap { week, weekSends -> GradeTrendPoint? in
                guard let week,
                      let hardest = hardestGrade(weekSends.compactMap { $0.route?.gradeRaw }, discipline: discipline)
                else { return nil }
                return GradeTrendPoint(weekStart: week, hardestSendGrade: hardest)
            }
            .sorted { $0.weekStart < $1.weekStart }
    }

    /// Start of the calendar week an attempt's session falls in, or nil if the
    /// attempt is detached from a session.
    private static func weekStart(of attempt: Attempt, calendar: Calendar) -> Date? {
        guard let date = attempt.session?.date else { return nil }
        return calendar.dateInterval(of: .weekOfYear, for: date)?.start
    }

    /// The hardest grade in `raws` on the discipline's scale, or nil if empty.
    /// Invalid grades for the discipline are ignored.
    private static func hardestGrade(_ raws: [String], discipline: Discipline) -> String? {
        raws.reduce(into: String?.none) { hardest, candidate in
            guard discipline.isValidGrade(candidate) else { return }
            guard let current = hardest else { hardest = candidate; return }
            if discipline.compareGrades(candidate, current) == .orderedDescending {
                hardest = candidate
            }
        }
    }
}
