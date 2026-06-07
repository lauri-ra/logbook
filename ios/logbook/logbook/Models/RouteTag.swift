//
//  RouteTag.swift
//  logbook
//
//  A reusable style tag (e.g. "crimpy", "powerful") applied to many routes.
//  DataStore seeds a default set and dedupes by normalized name.
//

import Foundation
import SwiftData

@Model
final class RouteTag {
    // Sync-ready fields.
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?
    var version: Int

    var name: String
    /// Normalized name for dedup/lookup. Stored so predicates can match it.
    var normalizedName: String

    // Inverse side of Route.tags (many-to-many).
    var routes: [Route] = []

    init(
        name: String,
        normalizedName: String,
        id: UUID = UUID(),
        createdAt: Date = .now
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.deletedAt = nil
        self.version = 1
        self.name = name
        self.normalizedName = normalizedName
    }

    var isLive: Bool { deletedAt == nil }
}
