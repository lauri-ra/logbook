//
//  Route.swift
//  logbook
//
//  A reusable route/problem referenced by attempts. Ascent style is derived
//  from attempt history, never stored here.
//

import Foundation
import SwiftData

@Model
final class Route {
    // Sync-ready fields.
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?
    var version: Int

    var name: String
    var disciplineRaw: String
    /// Grade as a raw scale string (e.g. "7a+"). Validated against discipline
    /// by DataStore.
    var gradeRaw: String
    var wallAngleRaw: String?
    /// Optional location metadata for the route itself.
    var locationName: String?

    // Attempts on this route, across all sessions. Nullify, not cascade.
    @Relationship(deleteRule: .nullify, inverse: \Attempt.route)
    var attempts: [Attempt] = []

    // Reusable style tags (many-to-many).
    @Relationship(inverse: \RouteTag.routes)
    var tags: [RouteTag] = []

    init(
        name: String,
        discipline: Discipline,
        gradeRaw: String,
        wallAngle: WallAngle? = nil,
        locationName: String? = nil,
        id: UUID = UUID(),
        createdAt: Date = .now
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.deletedAt = nil
        self.version = 1
        self.name = name
        self.disciplineRaw = discipline.rawValue
        self.gradeRaw = gradeRaw
        self.wallAngleRaw = wallAngle?.rawValue
        self.locationName = locationName
    }

    /// Typed accessor over the raw discipline field.
    var discipline: Discipline {
        get { Discipline(rawValue: disciplineRaw) ?? .sport }
        set { disciplineRaw = newValue.rawValue }
    }

    /// Typed accessor over the optional raw wall-angle field.
    var wallAngle: WallAngle? {
        get { wallAngleRaw.flatMap(WallAngle.init(rawValue:)) }
        set { wallAngleRaw = newValue?.rawValue }
    }

    var isLive: Bool { deletedAt == nil }
}
