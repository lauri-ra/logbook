//
//  Schema.swift
//  logbook
//
//  Versioned schema for the local store. The schema is wrapped in a
//  VersionedSchema from day one (cheap, keeps the door open), but the actual
//  SchemaMigrationPlan is deferred until the schema stabilizes — until then,
//  deleting the app in the simulator is the migration tool.
//

import Foundation
import SwiftData

enum SchemaV1: VersionedSchema {
    nonisolated static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    nonisolated static var models: [any PersistentModel.Type] {
        [ClimbSession.self, Route.self, Attempt.self, RouteTag.self]
    }
}

enum AppSchema {
    /// The current schema used to build model containers.
    ///
    /// Built once (`let`, not a computed property): every `Schema(versionedSchema:)`
    /// creates fresh CoreData entity descriptions for the same @Model classes, and
    /// registering many of them in one process traps SwiftData. Reusing a single
    /// Schema instance across all containers avoids that.
    static let current: Schema = Schema(versionedSchema: SchemaV1.self)
}
