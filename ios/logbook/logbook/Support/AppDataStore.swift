//
//  AppDataStore.swift
//  logbook
//
//  SwiftData (iOS 18+) ships its own `DataStore` protocol, so the bare name
//  `DataStore` is ambiguous in any file that imports SwiftData. This file does
//  not import SwiftData, so here `DataStore` resolves unambiguously to our
//  class — and `AppDataStore` is a clean alias usable from the SwiftUI/SwiftData
//  layer without qualification.
//

import Foundation

typealias AppDataStore = DataStore
