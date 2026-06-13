//
//  logbookApp.swift
//  logbook
//
//  App entry point. Owns the single on-disk ModelContainer and the DataStore
//  bound to its mainContext. Views read via @Query (the same mainContext,
//  injected by .modelContainer) and write only through the injected DataStore.
//

import SwiftUI
import SwiftData

@main
struct logbookApp: App {
    private let container: ModelContainer
    @State private var dataStore: AppDataStore

    init() {
        Appearance.configure()
        do {
            let container = try ModelContainer(for: AppSchema.current)
            self.container = container
            let store = AppDataStore(container: container)
            _dataStore = State(initialValue: store)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-uiTestSeed") {
                SampleData.seedIfEmpty(store)
            }
            #endif
        } catch {
            fatalError("Failed to create the model container: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(dataStore)
                .tint(Color("AccentColor"))
        }
        .modelContainer(container)
    }
}
