//
//  StatsTests.swift
//  logbookTests
//
//  Phase 4: discipline-scoped stats — headline numbers and chart series — over
//  a fixed fixture of attempts across several weeks.
//

import Foundation
import SwiftData
import Testing
@testable import logbook

@MainActor
struct StatsTests {

    /// Build a fixture and return the live store plus the calendar used for
    /// bucketing. The caller must hold the returned store: its in-memory
    /// container backs every model instance, and letting it deallocate would
    /// invalidate the attempts (`ModelContext.reset` trap).
    private func fixture() throws -> (store: logbook.DataStore, calendar: Calendar) {
        let calendar = utcCalendar()
        let store = try makeStore(calendar: calendar)
        let weekA = Date(timeIntervalSince1970: 1_700_000_000)
        let weekB = calendar.date(byAdding: .day, value: 7, to: weekA)!

        let gymA = try store.createSession(date: weekA, locationType: .indoor, locationName: "Gym")
        let gymB = try store.createSession(date: weekB, locationType: .indoor, locationName: "Gym")

        // Sport route flashed in week A at 6a.
        let flashRoute = try store.createRoute(name: "Flash", discipline: .sport, gradeRaw: "6a")
        try store.logAttempt(route: flashRoute, session: gymA, result: .sent, style: .lead)

        // Sport route projected: fell in week A, redpointed in week B at 7a.
        let projectRoute = try store.createRoute(name: "Project", discipline: .sport, gradeRaw: "7a")
        try store.logAttempt(route: projectRoute, session: gymA, result: .fell, style: .lead)
        try store.logAttempt(route: projectRoute, session: gymB, result: .sent, style: .lead)

        // Boulder route flashed in week A at 6c — a different discipline.
        let boulder = try store.createRoute(name: "Block", discipline: .boulder, gradeRaw: "6c")
        try store.logAttempt(route: boulder, session: gymA, result: .sent)

        return (store, calendar)
    }

    @Test func sportHeadlineNumbers() throws {
        let (store, calendar) = try fixture()
        let attempts = try store.context.fetch(FetchDescriptor<Attempt>())
        let stats = StatsCalculator.compute(attempts: attempts, discipline: .sport, calendar: calendar)

        #expect(stats.totalAttempts == 3)      // flash(1) + project fall(1) + project send(1)
        #expect(stats.totalSends == 2)
        #expect(abs(stats.sendRate - 2.0 / 3.0) < 1e-9)
        #expect(stats.hardestSend == "7a")     // the redpoint
        #expect(stats.hardestFlash == "6a")    // the flash; the 7a was a redpoint
    }

    @Test func sportWeeklyVolumeAndGradeTrend() throws {
        let (store, calendar) = try fixture()
        let attempts = try store.context.fetch(FetchDescriptor<Attempt>())
        let stats = StatsCalculator.compute(attempts: attempts, discipline: .sport, calendar: calendar)

        // Week A: flash send + project fall = 2. Week B: project send = 1.
        #expect(stats.weeklyVolume.map(\.count) == [2, 1])
        #expect(stats.weeklyVolume[0].weekStart < stats.weeklyVolume[1].weekStart)

        // Hardest send per week, ascending: 6a in week A, 7a in week B.
        #expect(stats.maxGradeTrend.map(\.hardestSendGrade) == ["6a", "7a"])
    }

    @Test func boulderStatsAreScopedSeparately() throws {
        let (store, calendar) = try fixture()
        let attempts = try store.context.fetch(FetchDescriptor<Attempt>())
        let stats = StatsCalculator.compute(attempts: attempts, discipline: .boulder, calendar: calendar)

        #expect(stats.totalAttempts == 1)
        #expect(stats.totalSends == 1)
        #expect(stats.sendRate == 1.0)
        #expect(stats.hardestSend == "6c")
        #expect(stats.hardestFlash == "6c")
        #expect(stats.weeklyVolume.map(\.count) == [1])
    }

    @Test func emptyInputYieldsEmptyStats() throws {
        let store = try makeStore()
        let attempts = try store.context.fetch(FetchDescriptor<Attempt>())
        let stats = StatsCalculator.compute(attempts: attempts, discipline: .sport)

        #expect(stats == .empty(.sport))
        #expect(stats.sendRate == 0)
        #expect(stats.hardestSend == nil)
        #expect(stats.weeklyVolume.isEmpty)
        #expect(stats.maxGradeTrend.isEmpty)
    }

    @Test func tombstonedAttemptsAreExcludedFromStats() throws {
        let calendar = utcCalendar()
        let store = try makeStore(calendar: calendar)
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")
        try store.logAttempt(route: route, session: session, result: .fell, style: .lead)
        let send = try store.logAttempt(route: route, session: session, result: .sent, style: .lead)

        try store.tombstoneAttempt(send)
        let attempts = try store.context.fetch(FetchDescriptor<Attempt>())
        let stats = StatsCalculator.compute(attempts: attempts, discipline: .sport, calendar: calendar)

        #expect(stats.totalAttempts == 1)   // only the live fall remains
        #expect(stats.totalSends == 0)
        #expect(stats.hardestSend == nil)
    }
}
