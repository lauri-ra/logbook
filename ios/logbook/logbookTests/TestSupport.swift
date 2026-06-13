//
//  TestSupport.swift
//  logbookTests
//
//  Shared helpers for persistence tests. The in-memory container keeps the
//  ModelContext on the main actor, matching how DataStore and views use it.
//

import Foundation
import SwiftData
@testable import logbook

/// A fresh in-memory ModelContainer built from the current schema.
@MainActor
func makeInMemoryContainer() throws -> ModelContainer {
    let schema = AppSchema.current
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: config)
}

/// A monotonic clock for deterministic updatedAt/version assertions. Each read
/// advances by one second. Not actor-isolated — it is only ever read from
/// inside the DataStore's main-actor `now` closure.
final class TestClock {
    private var current: Date
    init(start: Date = Date(timeIntervalSince1970: 1_000_000)) { current = start }
    func tick() -> Date {
        let value = current
        current = current.addingTimeInterval(1)
        return value
    }
}

/// A fixed UTC Gregorian calendar so day-bucketing is deterministic regardless
/// of the host time zone.
func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}

/// A DataStore backed by a fresh in-memory container, the given clock, and a
/// fixed UTC calendar.
@MainActor
func makeStore(clock: TestClock = TestClock(), calendar: Calendar = utcCalendar()) throws -> logbook.DataStore {
    // `logbook.DataStore` disambiguates from SwiftData's `DataStore` protocol,
    // which is also in scope here via `import SwiftData`.
    let container = try makeInMemoryContainer()
    return logbook.DataStore(container: container, now: { clock.tick() }, calendar: calendar)
}
