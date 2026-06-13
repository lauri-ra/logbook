//
//  SyncTrackable.swift
//  logbook
//
//  Shared surface for the sync-ready bookkeeping fields, so DataStore can stamp
//  updates and tombstones uniformly across all persistent models.
//

import Foundation

/// A persistent record carrying sync bookkeeping. MainActor-isolated to match
/// the @Model classes, which live on the main-actor ModelContext.
@MainActor
protocol SyncTrackable: AnyObject {
    var updatedAt: Date { get set }
    var deletedAt: Date? { get set }
    var version: Int { get set }
}

extension ClimbSession: SyncTrackable {}
extension Route: SyncTrackable {}
extension Attempt: SyncTrackable {}
extension RouteTag: SyncTrackable {}
