//
//  SampleData.swift
//  logbook
//
//  In-memory, pre-populated container + store for SwiftUI previews. Production
//  launches with an empty on-disk store; this is only for #Preview.
//

import Foundation
import SwiftData

enum SampleData {
    /// A fresh in-memory container on the current schema, for previews.
    static let previewContainer: ModelContainer = {
        let config = ModelConfiguration(schema: AppSchema.current, isStoredInMemoryOnly: true)
        // swiftlint:disable:next force_try
        return try! ModelContainer(for: AppSchema.current, configurations: config)
    }()

    /// A DataStore bound to the preview container, with sample data populated.
    /// Accessing this also populates `previewContainer` (same mainContext).
    static let previewStore: AppDataStore = {
        let store = AppDataStore(container: previewContainer)
        try? populate(store)
        return store
    }()

    /// Seed sample data into a real (on-disk) store only if it is empty. Used by
    /// UI tests via the `-uiTestSeed` launch argument; never called in normal use.
    static func seedIfEmpty(_ store: AppDataStore) {
        let routeCount = (try? store.context.fetchCount(FetchDescriptor<Route>())) ?? 0
        guard routeCount == 0 else { return }
        try? populate(store)
    }

    private static func populate(_ store: AppDataStore) throws {
        let session = try store.sessionForToday(locationType: .indoor, locationName: "Boulder House")
        try store.updateSession(
            session, fatigue: 2, skin: 4, sleep: 3, warmedUp: true,
            notes: "Felt strong", startTime: nil, endTime: nil
        )

        let arete = try store.createRoute(name: "Yellow Arete", discipline: .boulder, gradeRaw: "6b")
        try store.logBatch(route: arete, session: session, count: 3, sentPositions: [2])

        let streak = try store.createRoute(name: "Blue Streak", discipline: .sport, gradeRaw: "6c")
        try store.logAttempt(route: streak, session: session, result: .fell, style: .lead)
        try store.logAttempt(route: streak, session: session, result: .sent, style: .lead)

        let onsight = try store.createRoute(name: "Easy Warmup", discipline: .sport, gradeRaw: "5c")
        try store.logAttempt(route: onsight, session: session, result: .sent, style: .lead)
    }
}
