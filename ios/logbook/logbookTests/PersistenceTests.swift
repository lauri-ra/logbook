//
//  PersistenceTests.swift
//  logbookTests
//
//  Phase 2: schema loads, models persist, sync-ready defaults, two-way
//  relationships, and raw-enum round trips through typed accessors.
//

import Foundation
import SwiftData
import Testing
@testable import logbook

@MainActor
struct PersistenceTests {

    // MARK: Schema

    @Test func schemaLoadsAndContainerInitializes() throws {
        _ = try makeInMemoryContainer()
    }

    // MARK: Persistence

    @Test func allModelsPersistAndRefetch() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let session = ClimbSession(date: .now, locationType: .indoor, locationName: "Gym", normalizedLocationKey: "gym")
        let route = Route(name: "Test Route", discipline: .sport, gradeRaw: "6a")
        let attempt = Attempt(result: .sent, orderIndex: 0, session: session, route: route)
        let tag = RouteTag(name: "Crimpy", normalizedName: "crimpy")

        context.insert(session)
        context.insert(route)
        context.insert(attempt)
        context.insert(tag)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<ClimbSession>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Route>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Attempt>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<RouteTag>()) == 1)
    }

    // MARK: Sync-ready defaults

    @Test func newRecordsHaveSyncReadyDefaults() throws {
        let route = Route(name: "R", discipline: .boulder, gradeRaw: "6a")
        let other = Route(name: "R2", discipline: .boulder, gradeRaw: "6a")
        #expect(route.id != other.id) // ids are distinct UUIDs
        #expect(route.deletedAt == nil)
        #expect(route.version == 1)
        #expect(route.createdAt == route.updatedAt)
        #expect(route.isLive)
    }

    // MARK: Relationships (both directions)

    @Test func attemptConnectsToSessionAndRouteBothWays() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let session = ClimbSession(date: .now, locationType: .outdoor, locationName: "Crag", normalizedLocationKey: "crag")
        let route = Route(name: "Proj", discipline: .sport, gradeRaw: "7a")
        let attempt = Attempt(result: .fell, orderIndex: 0, style: .lead, session: session, route: route)

        context.insert(session)
        context.insert(route)
        context.insert(attempt)
        try context.save()

        // Forward refs from the attempt.
        #expect(attempt.session?.id == session.id)
        #expect(attempt.route?.id == route.id)
        // Inverse collections populated.
        #expect(session.attempts.map(\.id) == [attempt.id])
        #expect(route.attempts.map(\.id) == [attempt.id])
    }

    @Test func routeAndTagConnectManyToManyBothWays() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let route = Route(name: "R", discipline: .boulder, gradeRaw: "6c")
        let tag = RouteTag(name: "Slopers", normalizedName: "slopers")
        route.tags.append(tag)

        context.insert(route)
        context.insert(tag)
        try context.save()

        #expect(route.tags.map(\.id) == [tag.id])
        #expect(tag.routes.map(\.id) == [route.id])
    }

    // MARK: Raw enum round trips through typed accessors

    @Test func enumAccessorsRoundTripInMemory() {
        let session = ClimbSession(date: .now, locationType: .outdoor, locationName: "X", normalizedLocationKey: "x")
        session.locationType = .indoor
        #expect(session.locationTypeRaw == "indoor")
        #expect(session.locationType == .indoor)

        let route = Route(name: "X", discipline: .sport, gradeRaw: "6a")
        route.discipline = .boulder
        route.wallAngle = .overhang
        #expect(route.disciplineRaw == "boulder")
        #expect(route.wallAngleRaw == "overhang")
        #expect(route.discipline == .boulder)
        #expect(route.wallAngle == .overhang)
        route.wallAngle = nil
        #expect(route.wallAngleRaw == nil)

        let attempt = Attempt(result: .sent, orderIndex: 3)
        attempt.result = .hung
        attempt.style = .topRope
        #expect(attempt.resultRaw == "hung")
        #expect(attempt.styleRaw == "topRope")
        #expect(attempt.result == .hung)
        #expect(attempt.style == .topRope)
        #expect(!attempt.isSend)
    }

    @Test func enumAccessorsSurvivePersistRoundTrip() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let route = Route(name: "Persisted", discipline: .sport, gradeRaw: "7b+", wallAngle: .roof)
        context.insert(route)
        try context.save()

        let refetched = try #require(try context.fetch(FetchDescriptor<Route>()).first)
        #expect(refetched.discipline == .sport)
        #expect(refetched.wallAngle == .roof)
        #expect(refetched.gradeRaw == "7b+")
    }
}
