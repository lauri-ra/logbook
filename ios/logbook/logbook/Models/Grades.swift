//
//  Grades.swift
//  logbook
//
//  Ordered grade ladders for the two MVP scales: French (sport) and Font
//  (boulder). Raw values are the display strings and are what gets persisted,
//  so they must stay stable. Declaration order is the grade order.
//
//  No conversion tables, V-scale, UIAA, or gym circuits yet — see the plan.
//

import Foundation

/// A single grade on an ordered scale. Conformers get `Comparable` for free
/// from declaration order.
protocol ClimbingGrade: RawRepresentable, CaseIterable, Comparable, Hashable, Sendable
where RawValue == String, AllCases == [Self] {}

extension ClimbingGrade {
    /// Position on the ladder; lower is easier.
    nonisolated var ladderIndex: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    nonisolated static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.ladderIndex < rhs.ladderIndex
    }
}

/// French sport grades, easy → hard.
nonisolated enum FrenchGrade: String, ClimbingGrade {
    case f3 = "3"
    case f4 = "4"
    case f5a = "5a"
    case f5b = "5b"
    case f5c = "5c"
    case f6a = "6a"
    case f6aPlus = "6a+"
    case f6b = "6b"
    case f6bPlus = "6b+"
    case f6c = "6c"
    case f6cPlus = "6c+"
    case f7a = "7a"
    case f7aPlus = "7a+"
    case f7b = "7b"
    case f7bPlus = "7b+"
    case f7c = "7c"
    case f7cPlus = "7c+"
    case f8a = "8a"
    case f8aPlus = "8a+"
    case f8b = "8b"
    case f8bPlus = "8b+"
    case f8c = "8c"
    case f8cPlus = "8c+"
    case f9a = "9a"
    case f9aPlus = "9a+"
    case f9b = "9b"
    case f9bPlus = "9b+"
    case f9c = "9c"
}

/// Font boulder grades, easy → hard. Note the low end (4, 4+, 5, 5+) differs
/// from French — which is exactly why grades validate per discipline.
nonisolated enum FontGrade: String, ClimbingGrade {
    case f3 = "3"
    case f4 = "4"
    case f4Plus = "4+"
    case f5 = "5"
    case f5Plus = "5+"
    case f6a = "6a"
    case f6aPlus = "6a+"
    case f6b = "6b"
    case f6bPlus = "6b+"
    case f6c = "6c"
    case f6cPlus = "6c+"
    case f7a = "7a"
    case f7aPlus = "7a+"
    case f7b = "7b"
    case f7bPlus = "7b+"
    case f7c = "7c"
    case f7cPlus = "7c+"
    case f8a = "8a"
    case f8aPlus = "8a+"
    case f8b = "8b"
    case f8bPlus = "8b+"
    case f8c = "8c"
    case f8cPlus = "8c+"
    case f9a = "9a"
}

// MARK: - Discipline grade helpers

nonisolated extension Discipline {
    /// Ordered raw grade strings for this discipline, for picker lists.
    var gradeOptions: [String] {
        switch self {
        case .sport: FrenchGrade.allCases.map(\.rawValue)
        case .boulder: FontGrade.allCases.map(\.rawValue)
        }
    }

    /// Whether `raw` is a valid grade on this discipline's scale.
    func isValidGrade(_ raw: String) -> Bool {
        switch self {
        case .sport: FrenchGrade(rawValue: raw) != nil
        case .boulder: FontGrade(rawValue: raw) != nil
        }
    }

    /// Compare two raw grades on this discipline's scale.
    /// Returns `nil` if either grade is invalid for the discipline.
    func compareGrades(_ lhs: String, _ rhs: String) -> ComparisonResult? {
        switch self {
        case .sport:
            guard let a = FrenchGrade(rawValue: lhs), let b = FrenchGrade(rawValue: rhs) else { return nil }
            return Self.order(a, b)
        case .boulder:
            guard let a = FontGrade(rawValue: lhs), let b = FontGrade(rawValue: rhs) else { return nil }
            return Self.order(a, b)
        }
    }

    private static func order<G: ClimbingGrade>(_ a: G, _ b: G) -> ComparisonResult {
        if a == b { return .orderedSame }
        return a < b ? .orderedAscending : .orderedDescending
    }
}
