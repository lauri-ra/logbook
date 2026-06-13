//
//  DataStoreTests.swift
//  logbookTests
//
//  Phase 3: the write funnel. Validation, normalization, session identity,
//  stable order indices, batch expansion, and tombstoning.
//

import Foundation
import SwiftData
import Testing
@testable import logbook

@MainActor
struct DataStoreTests {

    // MARK: Sessions

    @Test func sessionCreationNormalizesDateAndLocation() throws {
        let calendar = utcCalendar()
        let store = try makeStore(calendar: calendar)
        let midday = Date(timeIntervalSince1970: 1_700_000_000) // some instant mid-day

        let session = try store.createSession(date: midday, locationType: .indoor, locationName: "  Boulder House ")

        #expect(session.date == calendar.startOfDay(for: midday))
        #expect(session.locationName == "Boulder House")
        #expect(session.normalizedLocationKey == "boulder house")
    }

    @Test func emptyLocationIsRejected() throws {
        let store = try makeStore()
        #expect(throws: DataStoreError.emptyLocationName) {
            try store.createSession(date: .now, locationType: .indoor, locationName: "   ")
        }
    }

    @Test func sessionForTodayReusesOnlyMatchingLiveDayAndLocation() throws {
        let calendar = utcCalendar()
        let store = try makeStore(calendar: calendar)
        let day = Date(timeIntervalSince1970: 1_700_000_000)

        let base = try store.sessionForToday(locationType: .indoor, locationName: "Gym", on: day)

        // Same day + location, different case/whitespace → reused.
        let reused = try store.sessionForToday(locationType: .indoor, locationName: "  gym ", on: day)
        #expect(reused.id == base.id)

        // Different location type → new.
        let otherType = try store.sessionForToday(locationType: .outdoor, locationName: "Gym", on: day)
        #expect(otherType.id != base.id)

        // Different location name → new.
        let otherName = try store.sessionForToday(locationType: .indoor, locationName: "Crag", on: day)
        #expect(otherName.id != base.id)

        // Different day → new.
        let nextDay = calendar.date(byAdding: .day, value: 1, to: day)!
        let otherDay = try store.sessionForToday(locationType: .indoor, locationName: "Gym", on: nextDay)
        #expect(otherDay.id != base.id)

        // Tombstoned sessions are never reused.
        try store.tombstoneSession(base)
        let afterDelete = try store.sessionForToday(locationType: .indoor, locationName: "Gym", on: day)
        #expect(afterDelete.id != base.id)
        #expect(afterDelete.isLive)
    }

    @Test func wellnessRatingsValidate1Through5() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")

        #expect(throws: DataStoreError.invalidWellnessRating(value: 6)) {
            try store.updateSession(session, fatigue: 6, skin: nil, sleep: nil, warmedUp: nil, notes: nil, startTime: nil, endTime: nil)
        }
        #expect(throws: DataStoreError.invalidWellnessRating(value: 0)) {
            try store.updateSession(session, fatigue: nil, skin: 0, sleep: nil, warmedUp: nil, notes: nil, startTime: nil, endTime: nil)
        }

        try store.updateSession(session, fatigue: 3, skin: 5, sleep: 1, warmedUp: true, notes: "solid", startTime: nil, endTime: nil)
        #expect(session.fatigue == 3)
        #expect(session.skin == 5)
        #expect(session.version == 2) // bumped from 1
    }

    @Test func endBeforeStartTimesAreRejected() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let earlier = Date(timeIntervalSince1970: 1000)
        let later = Date(timeIntervalSince1970: 2000)

        #expect(throws: DataStoreError.endBeforeStart) {
            try store.updateSession(session, fatigue: nil, skin: nil, sleep: nil, warmedUp: nil, notes: nil, startTime: later, endTime: earlier)
        }
        // Correct order is accepted.
        try store.updateSession(session, fatigue: nil, skin: nil, sleep: nil, warmedUp: nil, notes: nil, startTime: earlier, endTime: later)
        #expect(session.startTime == earlier)
        #expect(session.endTime == later)
    }

    // MARK: Routes

    @Test func routeGradesValidateAgainstDiscipline() throws {
        let store = try makeStore()

        #expect(throws: DataStoreError.invalidGrade(grade: "5+", discipline: .sport)) {
            try store.createRoute(name: "x", discipline: .sport, gradeRaw: "5+") // Font-only
        }
        #expect(throws: DataStoreError.invalidGrade(grade: "5c", discipline: .boulder)) {
            try store.createRoute(name: "x", discipline: .boulder, gradeRaw: "5c") // French-only
        }

        let sport = try store.createRoute(name: "x", discipline: .sport, gradeRaw: "6a")
        #expect(sport.gradeRaw == "6a")
    }

    @Test func blankRouteNamesGenerateADefault() throws {
        let store = try makeStore()

        let blank = try store.createRoute(name: "   ", discipline: .sport, gradeRaw: "6a")
        #expect(blank.name == "6a route")

        let boulder = try store.createRoute(name: "", discipline: .boulder, gradeRaw: "7a")
        #expect(boulder.name == "7a boulder")

        let named = try store.createRoute(name: "The Crux", discipline: .sport, gradeRaw: "7a")
        #expect(named.name == "The Crux")
    }

    // MARK: Attempts

    @Test func attemptsGetStableNonReusedOrderIndices() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")

        let a0 = try store.logAttempt(route: route, session: session, result: .fell)
        let a1 = try store.logAttempt(route: route, session: session, result: .fell)
        let a2 = try store.logAttempt(route: route, session: session, result: .sent)
        #expect([a0.orderIndex, a1.orderIndex, a2.orderIndex] == [0, 1, 2] as [Int])

        // Deleting an attempt must not free its index for reuse.
        try store.tombstoneAttempt(a1)
        let a3 = try store.logAttempt(route: route, session: session, result: .fell)
        #expect(a3.orderIndex == 3)
    }

    @Test func batchEntryExpandsIntoOrderedAttempts() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")

        let batch = try store.logBatch(route: route, session: session, count: 5, sentPositions: [1, 3])
        #expect(batch.map(\.orderIndex) == [0, 1, 2, 3, 4] as [Int])
        #expect(batch.map(\.result) == [.fell, .sent, .fell, .sent, .fell] as [AttemptResult])

        // A second batch continues the index sequence.
        let more = try store.logBatch(route: route, session: session, count: 2, sentPositions: [0])
        #expect(more.map(\.orderIndex) == [5, 6] as [Int])
        #expect(more.map(\.result) == [.sent, .fell] as [AttemptResult])

        #expect(throws: DataStoreError.emptyBatchCount) {
            try store.logBatch(route: route, session: session, count: 0, sentPositions: [])
        }
    }

    @Test func updateAttemptStampsUpdatedAtAndVersion() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")
        let attempt = try store.logAttempt(route: route, session: session, result: .fell)

        let before = attempt.updatedAt
        try store.updateAttempt(attempt, result: .sent, style: .lead)

        #expect(attempt.result == .sent)
        #expect(attempt.style == .lead)
        #expect(attempt.version == 2)
        #expect(attempt.updatedAt > before)
    }

    @Test func repeatAttemptClonesRouteSessionAndStyle() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")
        let original = try store.logAttempt(route: route, session: session, result: .fell, style: .topRope)

        let repeated = try store.repeatAttempt(original)
        #expect(repeated.id != original.id)
        #expect(repeated.route?.id == route.id)
        #expect(repeated.session?.id == session.id)
        #expect(repeated.style == .topRope)
        #expect(repeated.orderIndex == 1)
    }

    // MARK: Tombstones

    @Test func tombstoningSessionAlsoTombstonesItsAttempts() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")
        let a0 = try store.logAttempt(route: route, session: session, result: .sent)
        let a1 = try store.logAttempt(route: route, session: session, result: .fell)

        try store.tombstoneSession(session)

        #expect(!session.isLive)
        #expect(!a0.isLive)
        #expect(!a1.isLive)
        #expect(route.isLive) // the route itself is untouched
    }

    @Test func tombstoningRouteAlsoTombstonesItsAttempts() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")
        let attempt = try store.logAttempt(route: route, session: session, result: .sent)

        try store.tombstoneRoute(route)

        #expect(!route.isLive)
        #expect(!attempt.isLive)
        #expect(session.isLive) // the session itself is untouched
    }

    // MARK: Tags

    @Test func seedingDefaultTagsIsIdempotent() throws {
        let store = try makeStore()

        try store.seedDefaultTags()
        let firstCount = try store.context.fetchCount(FetchDescriptor<RouteTag>())
        #expect(firstCount == logbook.DataStore.defaultTagNames.count)

        try store.seedDefaultTags()
        let secondCount = try store.context.fetchCount(FetchDescriptor<RouteTag>())
        #expect(secondCount == firstCount) // no duplicates
    }

    @Test func findOrCreateTagDedupesByNormalizedName() throws {
        let store = try makeStore()
        let first = try store.findOrCreateTag(name: "Crimpy")
        let again = try store.findOrCreateTag(name: "  crimpy ")
        #expect(first.id == again.id)
        #expect(try store.context.fetchCount(FetchDescriptor<RouteTag>()) == 1)
    }
}
