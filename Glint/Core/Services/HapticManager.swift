//
//  HapticManager.swift
//  Glint
//
//  Centralized haptics so feedback feels consistent across scanners.
//

import UIKit

enum HapticManager {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func threat() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    /// Intensity-scaled tick used by the magnetic gauge as readings climb.
    static func tick(intensity: CGFloat) {
        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.impactOccurred(intensity: max(0, min(1, intensity)))
    }
}
