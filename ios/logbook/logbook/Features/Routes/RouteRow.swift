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
        HStack(spacing: 12) {
            GradePill(grade: route.gradeRaw)
            VStack(alignment: .leading, spacing: 2) {
                Text(route.name)
                    .font(.headline)
                    .fontDesign(.rounded)
                Text(route.discipline.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(AscentDerivation.status(route.attempts).label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
