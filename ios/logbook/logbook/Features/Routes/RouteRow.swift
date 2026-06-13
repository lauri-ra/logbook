//
//  RouteRow.swift
//  logbook
//
//  Compact route summary: name, grade, discipline, and derived status.
//

import SwiftUI

struct RouteRow: View {
    let route: Route

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(route.name)
                .font(.headline)
            HStack(spacing: 8) {
                Text(route.gradeRaw)
                Text(route.discipline.label)
                Spacer()
                Text(AscentDerivation.status(route.attempts).label)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
