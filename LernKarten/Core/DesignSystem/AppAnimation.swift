import SwiftUI

/// Shared motion curves so the whole app moves with one rhythm.
enum AppAnimation {
    /// Default for state changes: answers, feedback, selection.
    static let standard = Animation.spring(response: 0.35, dampingFraction: 0.85)
    /// Snappy for small elements: chips, highlights, toggles.
    static let quick = Animation.spring(response: 0.25, dampingFraction: 0.9)
    /// Card flip.
    static let flip = Animation.spring(response: 0.5, dampingFraction: 0.82)
    /// Moving to the next or previous flashcard.
    static let cardSlide = Animation.spring(response: 0.4, dampingFraction: 0.92)
    /// Progress bars.
    static let progress = Animation.easeInOut(duration: 0.4)

    /// Returns `nil` when the user turned on Reduce Motion, so changes happen instantly.
    static func respectingReduceMotion(_ animation: Animation, isReduceMotionEnabled: Bool) -> Animation? {
        isReduceMotionEnabled ? nil : animation
    }
}

extension AnyTransition {
    /// Next question slides in from the trailing edge, previous one leaves to the leading edge.
    static var questionAdvance: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    /// Feedback panels rise from the bottom.
    static var feedbackAppear: AnyTransition {
        .move(edge: .bottom).combined(with: .opacity)
    }
}

extension View {
    /// Like `animation(_:value:)` but disabled under Reduce Motion.
    func motionAwareAnimation<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
        modifier(MotionAwareAnimation(animation: animation, value: value))
    }
}

private struct MotionAwareAnimation<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionEnabled
    let animation: Animation
    let value: Value

    func body(content: Content) -> some View {
        content.animation(isReduceMotionEnabled ? nil : animation, value: value)
    }
}

/// `withAnimation` that honours Reduce Motion.
@MainActor
func withMotionAwareAnimation<Result>(_ animation: Animation = AppAnimation.standard, _ body: () throws -> Result) rethrows -> Result {
    #if os(iOS)
    let isReduceMotionEnabled = UIAccessibility.isReduceMotionEnabled
    #else
    let isReduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    #endif
    return try withAnimation(isReduceMotionEnabled ? nil : animation, body)
}
