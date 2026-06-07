//
//  Attempt.swift
//  logbook
//
//  A single structured attempt event on a route, within a session. Append-heavy
//  training data — the source of truth for derived ascent style.
//

import Foundation
import SwiftData

@Model
final class Attempt {
    // Sync-ready fields.
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?
    var version: Int

    var resultRaw: String
    /// Lead vs top-rope for sport; nil for bouldering.
    var styleRaw: String?
    /// Stable, non-reused ordering within a session (the sequence climbed that
    /// day). Cross-session derivation orders by session date first, then this.
    var orderIndex: Int

    var session: ClimbSession?
    var route: Route?

    init(
        result: AttemptResult,
        orderIndex: Int,
        style: AttemptStyle? = nil,
        session: ClimbSession? = nil,
        route: Route? = nil,
        id: UUID = UUID(),
        createdAt: Date = .now
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.deletedAt = nil
        self.version = 1
        self.resultRaw = result.rawValue
        self.styleRaw = style?.rawValue
        self.orderIndex = orderIndex
        self.session = session
        self.route = route
    }

    /// Typed accessor over the raw result field.
    var result: AttemptResult {
        get { AttemptResult(rawValue: resultRaw) ?? .fell }
        set { resultRaw = newValue.rawValue }
    }

    /// Typed accessor over the optional raw style field.
    var style: AttemptStyle? {
        get { styleRaw.flatMap(AttemptStyle.init(rawValue:)) }
        set { styleRaw = newValue?.rawValue }
    }

    /// Whether this attempt cleanly completed the climb.
    var isSend: Bool { result.isSend }

    var isLive: Bool { deletedAt == nil }
}
