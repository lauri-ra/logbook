//
//  GradePill.swift
//  logbook
//
//  The one custom component: a compact, rounded capsule showing a grade. Used
//  everywhere a route surfaces, so a grade always reads the same way.
//

import SwiftUI

struct GradePill: View {
    let grade: String

    var body: some View {
        Text(grade)
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.quaternary, in: Capsule())
            .foregroundStyle(.primary)
    }
}

#Preview {
    HStack {
        GradePill(grade: "6a")
        GradePill(grade: "7b+")
        GradePill(grade: "8c")
    }
    .padding()
}
