//
//  DisplayLabels.swift
//  logbook
//
//  Presentation-only display strings for the domain enums and derived types.
//  Kept out of the domain layer so the model stays presentation-agnostic.
//

import Foundation

extension Discipline {
    var label: String { self == .sport ? "Sport" : "Boulder" }
}

extension LocationType {
    var label: String { self == .indoor ? "Indoor" : "Outdoor" }
}

extension WallAngle {
    var label: String { rawValue.capitalized }
}

extension AttemptResult {
    var label: String {
        switch self {
        case .sent: "Sent"
        case .hung: "Hung"
        case .fell: "Fell"
        }
    }
}

extension AttemptStyle {
    var label: String { self == .lead ? "Lead" : "Top rope" }
}

extension RouteStatus {
    var label: String {
        switch self {
        case .unclimbed: "Unclimbed"
        case .project: "Project"
        case .sent: "Sent"
        case .flashed: "Flashed"
        }
    }
}
