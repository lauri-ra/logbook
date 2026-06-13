//
//  DataStore.swift
//  logbook
//
//  The single write funnel. Every product mutation flows through here:
//  validation, normalization, updatedAt/version stamping, and tombstoning.
//  Views may read via @Query directly, but never mutate the context themselves.
//

import Foundation
import SwiftData

enum DataStoreError: Error, Equatable {
    case emptyLocationName
    case invalidGrade(grade: String, discipline: Discipline)
    case invalidWellnessRating(value: Int)
    case endBeforeStart
    case emptyBatchCount
}

@MainActor
@Observable
final class DataStore {
    let context: ModelContext

    /// Injected clock and calendar keep stamping and day-bucketing deterministic
    /// in tests.
    @ObservationIgnored private let container: ModelContainer?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar

    init(context: ModelContext, now: @escaping () -> Date = { .now }, calendar: Calendar = .current) {
        self.context = context
        self.container = nil
        self.now = now
        self.calendar = calendar
    }

    convenience init(container: ModelContainer, now: @escaping () -> Date = { .now }, calendar: Calendar = .current) {
        self.init(context: container.mainContext, container: container, now: now, calendar: calendar)
    }

    private init(
        context: ModelContext,
        container: ModelContainer,
        now: @escaping () -> Date,
        calendar: Calendar
    ) {
        self.context = context
        self.container = container
        self.now = now
        self.calendar = calendar
    }

    // MARK: - Normalization

    /// Trim → collapse internal whitespace → lowercase. Used for the location
    /// and tag identity keys.
    static func normalizedKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .lowercased()
    }

    private func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    // MARK: - Stamping

    private func touch(_ model: any SyncTrackable) {
        model.updatedAt = now()
        model.version += 1
    }

    private func tombstone(_ model: any SyncTrackable) {
        let stamp = now()
        model.deletedAt = stamp
        model.updatedAt = stamp
        model.version += 1
    }

    // MARK: - Sessions

    @discardableResult
    func createSession(date: Date, locationType: LocationType, locationName: String) throws -> ClimbSession {
        let displayName = locationName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !displayName.isEmpty else { throw DataStoreError.emptyLocationName }

        let createdAt = now()
        let session = ClimbSession(
            date: startOfDay(date),
            locationType: locationType,
            locationName: displayName,
            normalizedLocationKey: Self.normalizedKey(locationName),
            createdAt: createdAt
        )
        context.insert(session)
        try context.save()
        return session
    }

    /// Reuse a live session matching the given day + location, or create one.
    /// Only a session with the same calendar day, location type, and normalized
    /// location key is reused — never a tombstoned one.
    @discardableResult
    func sessionForToday(locationType: LocationType, locationName: String, on day: Date? = nil) throws -> ClimbSession {
        let displayName = locationName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !displayName.isEmpty else { throw DataStoreError.emptyLocationName }

        let targetDay = startOfDay(day ?? now())
        let key = Self.normalizedKey(locationName)
        let typeRaw = locationType.rawValue

        // Filter in Swift rather than via #Predicate: SwiftData predicate
        // fetches are fragile (they trap across multiple in-memory containers in
        // tests), and at a single user's data scale an in-memory filter is cheap.
        let match = try context.fetch(FetchDescriptor<ClimbSession>()).first { session in
            session.isLive
                && session.normalizedLocationKey == key
                && session.locationTypeRaw == typeRaw
                && startOfDay(session.date) == targetDay
        }
        if let match { return match }

        return try createSession(date: targetDay, locationType: locationType, locationName: locationName)
    }

    func updateSession(
        _ session: ClimbSession,
        fatigue: Int?,
        skin: Int?,
        sleep: Int?,
        warmedUp: Bool?,
        notes: String?,
        startTime: Date?,
        endTime: Date?
    ) throws {
        try validateRating(fatigue)
        try validateRating(skin)
        try validateRating(sleep)
        if let startTime, let endTime, endTime < startTime {
            throw DataStoreError.endBeforeStart
        }

        session.fatigue = fatigue
        session.skin = skin
        session.sleep = sleep
        session.warmedUp = warmedUp
        session.notes = notes
        session.startTime = startTime
        session.endTime = endTime
        touch(session)
        try context.save()
    }

    private func validateRating(_ value: Int?) throws {
        if let value, !(1...5).contains(value) {
            throw DataStoreError.invalidWellnessRating(value: value)
        }
    }

    // MARK: - Routes

    @discardableResult
    func createRoute(
        name: String,
        discipline: Discipline,
        gradeRaw: String,
        wallAngle: WallAngle? = nil,
        locationName: String? = nil
    ) throws -> Route {
        guard discipline.isValidGrade(gradeRaw) else {
            throw DataStoreError.invalidGrade(grade: gradeRaw, discipline: discipline)
        }

        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? Self.defaultRouteName(gradeRaw: gradeRaw, discipline: discipline) : trimmed

        let route = Route(
            name: finalName,
            discipline: discipline,
            gradeRaw: gradeRaw,
            wallAngle: wallAngle,
            locationName: locationName?.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: now()
        )
        context.insert(route)
        try context.save()
        return route
    }

    func updateRoute(
        _ route: Route,
        name: String,
        gradeRaw: String,
        wallAngle: WallAngle?,
        locationName: String?
    ) throws {
        guard route.discipline.isValidGrade(gradeRaw) else {
            throw DataStoreError.invalidGrade(grade: gradeRaw, discipline: route.discipline)
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        route.name = trimmed.isEmpty ? Self.defaultRouteName(gradeRaw: gradeRaw, discipline: route.discipline) : trimmed
        route.gradeRaw = gradeRaw
        route.wallAngle = wallAngle
        route.locationName = locationName?.trimmingCharacters(in: .whitespacesAndNewlines)
        touch(route)
        try context.save()
    }

    static func defaultRouteName(gradeRaw: String, discipline: Discipline) -> String {
        "\(gradeRaw) \(discipline == .sport ? "route" : "boulder")"
    }

    // MARK: - Tags

    /// A curated default set of style tags, seeded once.
    static let defaultTagNames = [
        "Crimpy", "Slopey", "Pinchy", "Powerful", "Technical",
        "Dynamic", "Slab", "Overhanging", "Endurance", "Balancy",
    ]

    func seedDefaultTags() throws {
        let existing = try context.fetch(FetchDescriptor<RouteTag>())
        var existingKeys = Set(existing.map(\.normalizedName))
        var inserted = false
        for name in Self.defaultTagNames {
            let key = Self.normalizedKey(name)
            guard !existingKeys.contains(key) else { continue }
            context.insert(RouteTag(name: name, normalizedName: key, createdAt: now()))
            existingKeys.insert(key)
            inserted = true
        }
        if inserted { try context.save() }
    }

    @discardableResult
    func findOrCreateTag(name: String) throws -> RouteTag {
        let key = Self.normalizedKey(name)
        // In-Swift filter (see sessionForToday) rather than a #Predicate fetch.
        if let existing = try context.fetch(FetchDescriptor<RouteTag>())
            .first(where: { $0.isLive && $0.normalizedName == key }) {
            return existing
        }
        let display = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let tag = RouteTag(name: display, normalizedName: key, createdAt: now())
        context.insert(tag)
        try context.save()
        return tag
    }

    // MARK: - Attempts

    /// Next stable, non-reused order index for a session. Includes tombstoned
    /// attempts in the max so indices are never reused after a delete.
    private func nextOrderIndex(in session: ClimbSession) -> Int {
        (session.attempts.map(\.orderIndex).max() ?? -1) + 1
    }

    @discardableResult
    func logAttempt(
        route: Route,
        session: ClimbSession,
        result: AttemptResult,
        style: AttemptStyle? = nil
    ) throws -> Attempt {
        let attempt = Attempt(
            result: result,
            orderIndex: nextOrderIndex(in: session),
            style: style,
            session: session,
            route: route,
            createdAt: now()
        )
        context.insert(attempt)
        try context.save()
        return attempt
    }

    /// Expand a batch entry — "N attempts, with sends at these positions" —
    /// into N ordered attempts. `sentPositions` are 0-based within the batch.
    @discardableResult
    func logBatch(
        route: Route,
        session: ClimbSession,
        count: Int,
        sentPositions: Set<Int>,
        style: AttemptStyle? = nil
    ) throws -> [Attempt] {
        guard count > 0 else { throw DataStoreError.emptyBatchCount }

        let start = nextOrderIndex(in: session)
        var attempts: [Attempt] = []
        for position in 0..<count {
            let result: AttemptResult = sentPositions.contains(position) ? .sent : .fell
            let attempt = Attempt(
                result: result,
                orderIndex: start + position,
                style: style,
                session: session,
                route: route,
                createdAt: now()
            )
            context.insert(attempt)
            attempts.append(attempt)
        }
        try context.save()
        return attempts
    }

    @discardableResult
    func repeatAttempt(_ attempt: Attempt, result: AttemptResult? = nil) throws -> Attempt {
        guard let session = attempt.session, let route = attempt.route else {
            // A detached attempt cannot be repeated into a session/route.
            throw DataStoreError.emptyBatchCount
        }
        return try logAttempt(
            route: route,
            session: session,
            result: result ?? attempt.result,
            style: attempt.style
        )
    }

    func updateAttempt(_ attempt: Attempt, result: AttemptResult, style: AttemptStyle?) throws {
        attempt.result = result
        attempt.style = style
        touch(attempt)
        try context.save()
    }

    // MARK: - Tombstones (soft deletes)

    func tombstoneAttempt(_ attempt: Attempt) throws {
        tombstone(attempt)
        try context.save()
    }

    /// Tombstone a session and all of its live attempts.
    func tombstoneSession(_ session: ClimbSession) throws {
        for attempt in session.attempts where attempt.isLive {
            tombstone(attempt)
        }
        tombstone(session)
        try context.save()
    }

    /// Tombstone a route and all of its live attempts.
    func tombstoneRoute(_ route: Route) throws {
        for attempt in route.attempts where attempt.isLive {
            tombstone(attempt)
        }
        tombstone(route)
        try context.save()
    }
}
