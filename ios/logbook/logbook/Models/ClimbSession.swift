//
//  ClimbSession.swift
//  logbook
//
//  A day + location container for attempts. Session identity is
//  date (calendar day) + locationType + normalizedLocationKey.
//

import Foundation
import SwiftData

@Model
final class ClimbSession {
    // Sync-ready fields (present on every persistent entity).
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?
    var version: Int

    // Identity: the calendar day (normalized to start of day) + location.
    var date: Date
    var locationTypeRaw: String
    /// Human-facing location name, as entered.
    var locationName: String
    /// Normalized key used for session identity / lookup. Stored (not computed)
    /// so predicates can match on it. Set by DataStore's normalizer in Phase 3.
    var normalizedLocationKey: String

    // Wellness metadata (1...5 ratings; nil = not recorded). Validated by DataStore.
    var fatigue: Int?
    var skin: Int?
    var sleep: Int?
    var warmedUp: Bool?
    var notes: String?

    // Optional session timing.
    var startTime: Date?
    var endTime: Date?

    // Attempts logged in this session. Nullify (not cascade): deletes are
    // tombstones handled by DataStore, never hard cascade.
    @Relationship(deleteRule: .nullify, inverse: \Attempt.session)
    var attempts: [Attempt] = []

    init(
        date: Date,
        locationType: LocationType,
        locationName: String,
        normalizedLocationKey: String,
        id: UUID = UUID(),
        createdAt: Date = .now
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.deletedAt = nil
        self.version = 1
        self.date = date
        self.locationTypeRaw = locationType.rawValue
        self.locationName = locationName
        self.normalizedLocationKey = normalizedLocationKey
    }

    /// Typed accessor over the raw location-type field.
    var locationType: LocationType {
        get { LocationType(rawValue: locationTypeRaw) ?? .indoor }
        set { locationTypeRaw = newValue.rawValue }
    }

    /// Whether this record is live (not tombstoned).
    var isLive: Bool { deletedAt == nil }
}
