//
//  Enums.swift
//  logbook
//
//  Domain primitives. Pure value types with stable String raw values so they
//  persist directly as raw fields and round-trip through typed accessors.
//

import Foundation

/// Climbing discipline. Sport (rope) is graded French; boulder is graded Font.
nonisolated enum Discipline: String, CaseIterable, Codable, Sendable {
    case sport
    case boulder
}

/// Where a session happened. Part of session identity (day + type + name).
nonisolated enum LocationType: String, CaseIterable, Codable, Sendable {
    case indoor
    case outdoor
}

/// Wall steepness, ordered shallow → steep. Used for analytics later.
nonisolated enum WallAngle: String, CaseIterable, Codable, Sendable {
    case slab
    case vertical
    case overhang
    case roof
}

/// The physical outcome of a single logged attempt.
///
/// Only `.sent` counts as a clean completion for ascent derivation.
/// `.hung` (worked/dogged with rest) and `.fell` are both non-sends, kept
/// distinct because "attempts to first send" analytics care about the
/// difference.
nonisolated enum AttemptResult: String, CaseIterable, Codable, Sendable {
    case sent
    case hung
    case fell

    /// Whether this attempt cleanly completed the climb.
    var isSend: Bool { self == .sent }
}

/// How a sport attempt was performed. `nil` for bouldering, where the
/// distinction does not apply.
nonisolated enum AttemptStyle: String, CaseIterable, Codable, Sendable {
    case lead
    case topRope
}

/// Derived classification of an ascent — never stored, always computed from
/// attempt history.
///
/// Onsight and flash are deliberately collapsed into `.flashOnsight`: the
/// no-beta vs with-beta distinction is external knowledge the app cannot infer
/// from attempt history. Only `.redpoint` (a clean send after at least one
/// prior attempt) is meaningfully derivable.
nonisolated enum AscentStyle: String, CaseIterable, Codable, Sendable {
    case flashOnsight
    case redpoint
}
