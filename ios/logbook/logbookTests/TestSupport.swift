//
//  TestSupport.swift
//  logbookTests
//
//  Shared helpers for persistence tests. The in-memory container keeps the
//  ModelContext on the main actor, matching how DataStore and views use it.
//

import Foundation
import SwiftData
@testable import logbook

/// A fresh in-memory ModelContainer built from the current schema.
@MainActor
func makeInMemoryContainer() throws -> ModelContainer {
    let schema = AppSchema.current
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: config)
}
