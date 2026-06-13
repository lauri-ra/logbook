//
//  Appearance.swift
//  logbook
//
//  Global UIKit appearance tweaks that SwiftUI can't yet express directly —
//  here, rounding the navigation bar's large and inline titles. Called once at
//  launch. Uses size 0 so Dynamic Type scaling is preserved.
//

import UIKit

enum Appearance {
    static func configure() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.largeTitleTextAttributes = [.font: rounded(.largeTitle, weight: .bold)]
        appearance.titleTextAttributes = [.font: rounded(.headline, weight: .semibold)]

        let bar = UINavigationBar.appearance()
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
    }

    /// A rounded-design system font at the given text style's size and weight.
    /// Builds a weighted system font first, then applies the rounded design to
    /// its descriptor — applying weight *after* `withDesign` drops the rounding.
    private static func rounded(_ style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
        let size = UIFont.preferredFont(forTextStyle: style).pointSize
        let systemFont = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = systemFont.fontDescriptor.withDesign(.rounded) else { return systemFont }
        return UIFont(descriptor: descriptor, size: size)
    }
}
