//
//  DerivationTests.swift
//  logbookTests
//
//  Phase 4: ascent style and route status derived from attempt history.
//

import Foundation
import SwiftData
import Testing
@testable import logbook

@MainActor
struct DerivationTests {

    @Test func firstEverSendDerivesFlashOnsight() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6a")

        try store.logAttempt(route: route, session: session, result: .sent, style: .lead)

        #expect(AscentDerivation.ascentStyle(route.attempts) == .flashOnsight)
        #expect(AscentDerivation.attemptsToFirstSend(route.attempts) == 1)
        #expect(AscentDerivation.status(route.attempts) == .flashed)
    }

    @Test func sendAfterPriorAttemptsDerivesRedpoint() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "7a")

        try store.logAttempt(route: route, session: session, result: .fell, style: .lead)
        try store.logAttempt(route: route, session: session, result: .hung, style: .lead)
        try store.logAttempt(route: route, session: session, result: .sent, style: .lead)

        #expect(AscentDerivation.ascentStyle(route.attempts) == .redpoint)
        #expect(AscentDerivation.attemptsToFirstSend(route.attempts) == 3)
        #expect(AscentDerivation.status(route.attempts) == .sent)
    }

    @Test func unattemptedRouteIsUnclimbed() throws {
        let store = try makeStore()
        let route = try store.createRoute(name: "R", discipline: .boulder, gradeRaw: "6a")

        #expect(AscentDerivation.status(route.attempts) == .unclimbed)
        #expect(AscentDerivation.ascentStyle(route.attempts) == nil)
        #expect(AscentDerivation.attemptsToFirstSend(route.attempts) == nil)
    }

    @Test func unsentRouteIsAProject() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "7b")

        try store.logAttempt(route: route, session: session, result: .fell, style: .lead)
        try store.logAttempt(route: route, session: session, result: .hung, style: .lead)

        #expect(AscentDerivation.status(route.attempts) == .project)
        #expect(AscentDerivation.ascentStyle(route.attempts) == nil)
    }

    @Test func tombstonedAttemptsAreIgnored() throws {
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "6b")

        let fall = try store.logAttempt(route: route, session: session, result: .fell, style: .lead)
        try store.logAttempt(route: route, session: session, result: .sent, style: .lead)

        // With the prior fall live, the send is a redpoint.
        #expect(AscentDerivation.ascentStyle(route.attempts) == .redpoint)

        // Remove the prior fall: the send is now the first live attempt → flash.
        try store.tombstoneAttempt(fall)
        #expect(AscentDerivation.ascentStyle(route.attempts) == .flashOnsight)
        #expect(AscentDerivation.attemptsToFirstSend(route.attempts) == 1)
    }

    @Test func earlierSessionAttemptsCountEvenIfLoggedLater() throws {
        // The send is on a later day, logged FIRST; the fall is on an earlier
        // day, logged SECOND (later createdAt). Climbing order must put the
        // earlier-day fall first → redpoint, not flash.
        let calendar = utcCalendar()
        let store = try makeStore(calendar: calendar)
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = calendar.date(byAdding: .day, value: 1, to: day1)!
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "7a")

        let laterSession = try store.createSession(date: day2, locationType: .indoor, locationName: "Gym")
        try store.logAttempt(route: route, session: laterSession, result: .sent, style: .lead)

        let earlierSession = try store.createSession(date: day1, locationType: .indoor, locationName: "Gym")
        try store.logAttempt(route: route, session: earlierSession, result: .fell, style: .lead)

        #expect(AscentDerivation.ascentStyle(route.attempts) == .redpoint)
        #expect(AscentDerivation.attemptsToFirstSend(route.attempts) == 2)
    }

    @Test func topRopeSendsCanBeSeparatedFromLeadSends() throws {
        // First (chronologically) a top-rope send, then a lead fall, then a lead
        // send. Across all attempts the route was flashed (on top rope); scoped
        // to lead only, it was a redpoint.
        let store = try makeStore()
        let session = try store.createSession(date: .now, locationType: .indoor, locationName: "Gym")
        let route = try store.createRoute(name: "R", discipline: .sport, gradeRaw: "7a")

        try store.logAttempt(route: route, session: session, result: .sent, style: .topRope)
        try store.logAttempt(route: route, session: session, result: .fell, style: .lead)
        try store.logAttempt(route: route, session: session, result: .sent, style: .lead)

        #expect(AscentDerivation.ascentStyle(route.attempts) == .flashOnsight)

        let leadOnly = route.attempts.filter { $0.style == .lead }
        #expect(AscentDerivation.ascentStyle(leadOnly) == .redpoint)
    }
}
