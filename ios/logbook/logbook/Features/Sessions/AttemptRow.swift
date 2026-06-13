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
            Image(systemName: attempt.result.symbolName)
                .foregroundStyle(attempt.result.tint)
            Text(attempt.result.label)
            if let style = attempt.style {
                Text("· \(style.label)")
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .font(.subheadline)
    }
}
