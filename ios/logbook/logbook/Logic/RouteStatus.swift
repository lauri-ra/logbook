//
//  RouteStatus.swift
//  logbook
//
//  Derived project status for a route, computed from attempt history — never
//  stored. See AscentDerivation for the rules.
//

import Foundation

/// Where a route stands, derived from its (live) attempt history.
nonisolated enum RouteStatus: String, Sendable {
    /// No live attempts logged yet.
    case unclimbed
    /// Attempted, but not yet sent — an open project.
    case project
    /// Sent, but only after at least one prior attempt (a redpoint).
    case sent
    /// Sent on the very first attempt (a flash/onsight).
    case flashed
}
