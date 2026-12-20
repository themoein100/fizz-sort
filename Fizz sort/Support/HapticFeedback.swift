//
//  HapticFeedback.swift
//  Fizz sort
//

import UIKit

/// Centralizes the player's haptic preference so every game interaction
/// respects the setting chosen in the hub.
extension UIImpactFeedbackGenerator {
    func fizzImpactOccurred(intensity: CGFloat? = nil) {
        guard ProgressStore.shared.hapticsEnabled else { return }
        if let intensity {
            impactOccurred(intensity: intensity)
        } else {
            impactOccurred()
        }
    }
}

extension UINotificationFeedbackGenerator {
    func fizzNotificationOccurred(_ notificationType: UINotificationFeedbackGenerator.FeedbackType) {
        guard ProgressStore.shared.hapticsEnabled else { return }
        notificationOccurred(notificationType)
    }
}
