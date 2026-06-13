//
//  AscentDerivation.swift
//  logbook
//
//  Pure derivation over attempt history: chronological ordering, ascent style
//  (flash/onsight vs redpoint), route status, and attempts-to-first-send.
//
//  All functions consume plain attempt arrays and are independent of SwiftUI.
//  Tombstoned attempts are filtered out. Ordering is climbing-chronological:
//  session day first, then the within-session orderIndex — never createdAt,
//  which is logging time, not climbing time. createdAt is only a final stable
//  tiebreak for attempts that share a day and order index.
//

import Foundation

@MainActor
enum AscentDerivation {

    /// Live attempts in climbing-chronological order.
    static func chronological(_ attempts: [Attempt]) -> [Attempt] {
        attempts
            .filter(\.isLive)
            .sorted { lhs, rhs in
                let lDay = lhs.session?.date ?? .distantPast
                let rDay = rhs.session?.date ?? .distantPast
                if lDay != rDay { return lDay < rDay }
                if lhs.orderIndex != rhs.orderIndex { return lhs.orderIndex < rhs.orderIndex }
                return lhs.createdAt < rhs.createdAt
            }
    }

    /// The ascent style of the first send among these attempts, or `nil` if the
    /// route was never sent. A send on the very first attempt is flash/onsight;
    /// any send after a prior attempt is a redpoint.
    ///
    /// Pass a style-filtered array (e.g. only `.lead` attempts) to separate
    /// lead ascents from top-rope ascents.
    static func ascentStyle(_ attempts: [Attempt]) -> AscentStyle? {
        let ordered = chronological(attempts)
        guard let firstSendIndex = ordered.firstIndex(where: \.isSend) else { return nil }
        return firstSendIndex == 0 ? .flashOnsight : .redpoint
    }

    /// Number of attempts up to and including the first send (1-based), or `nil`
    /// if the route was never sent.
    static func attemptsToFirstSend(_ attempts: [Attempt]) -> Int? {
        let ordered = chronological(attempts)
        guard let firstSendIndex = ordered.firstIndex(where: \.isSend) else { return nil }
        return firstSendIndex + 1
    }

    /// Derived project status for a route's attempt history.
    static func status(_ attempts: [Attempt]) -> RouteStatus {
        let ordered = chronological(attempts)
        guard !ordered.isEmpty else { return .unclimbed }
        switch ascentStyle(ordered) {
        case .none: return .project
        case .flashOnsight: return .flashed
        case .redpoint: return .sent
        }
    }
}
