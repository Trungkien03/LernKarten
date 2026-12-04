import SwiftUI

/// Horizontal shake used to signal a wrong choice (the standard "no" gesture on Apple platforms).
struct ShakeEffect: GeometryEffect {
    var travelDistance: CGFloat = 8
    var shakeCount: CGFloat = 3
    /// Increase by 1 to play one shake.
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let offset = travelDistance * sin(animatableData * .pi * shakeCount * 2)
        return ProjectionTransform(CGAffineTransform(translationX: offset, y: 0))
    }
}

extension View {
    func shake(times shakeTrigger: Int) -> some View {
        modifier(ShakeEffect(animatableData: CGFloat(shakeTrigger)))
            .animation(.linear(duration: 0.4), value: shakeTrigger)
    }
}
