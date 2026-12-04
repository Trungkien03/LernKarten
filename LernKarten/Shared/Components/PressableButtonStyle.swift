import SwiftUI

/// Plain button style that gently shrinks while pressed, giving immediate touch feedback.
struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !isReduceMotionEnabled ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(AppAnimation.quick, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}
