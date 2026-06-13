//
//  AttemptRow.swift
//  logbook
//
//  One attempt line: result icon + label, with style as secondary text.
//

import SwiftUI

struct AttemptRow: View {
    let attempt: Attempt

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(attempt.result.label)
            if let style = attempt.style {
                Text("· \(style.label)")
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .font(.subheadline)
    }

    private var icon: String {
        switch attempt.result {
        case .sent: "checkmark.circle.fill"
        case .hung: "pause.circle.fill"
        case .fell: "xmark.circle"
        }
    }

    private var color: Color {
        switch attempt.result {
        case .sent: .green
        case .hung: .orange
        case .fell: .secondary
        }
    }
}
