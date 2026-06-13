//
//  Theme.swift
//  logbook
//
//  Presentation palette and per-result styling, in one place. The brand accent
//  ("Clay") lives in the AccentColor asset (light + dark); semantic result
//  colors are defined here as adaptive colors so they read well in both modes.
//
//  Hung is a gold/amber, deliberately yellower than the red-orange Clay accent
//  so the two never blur together.
//

import SwiftUI
import UIKit

extension Color {
    /// The brand accent (terracotta). Alias of the asset-backed accent color, so
    /// charts and highlights can name it explicitly.
    static var clay: Color { .accentColor }

    /// A clean send.
    static let resultSent = Color.green

    /// Worked/hung — a gold that stays distinct from the Clay accent.
    static let resultHung = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.92, green: 0.74, blue: 0.36, alpha: 1)
            : UIColor(red: 0.78, green: 0.58, blue: 0.18, alpha: 1)
    })

    /// A fall — intentionally quiet.
    static let resultFell = Color.secondary
}

extension View {
    /// Rounded, semibold, tabular figures — for stat values and counts.
    func statValue() -> some View {
        font(.system(.body, design: .rounded).weight(.semibold))
            .monospacedDigit()
    }
}

extension AttemptResult {
    /// SF Symbol representing the outcome.
    var symbolName: String {
        switch self {
        case .sent: "checkmark.circle.fill"
        case .hung: "pause.circle.fill"
        case .fell: "xmark.circle"
        }
    }

    /// Tint for the outcome's icon.
    var tint: Color {
        switch self {
        case .sent: .resultSent
        case .hung: .resultHung
        case .fell: .resultFell
        }
    }
}
