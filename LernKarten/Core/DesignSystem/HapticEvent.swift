import SwiftUI

/// Every place the app gives haptic feedback, mapped to the matching system feedback.
/// Using semantic events keeps feedback consistent: success always feels like success.
enum HapticEvent: Equatable {
    /// Correct answer, matched pair, finished round.
    case success
    /// Wrong answer, mismatched pair.
    case failure
    /// Typed answer is almost right — needs attention, not punishment.
    case warning
    /// Picking an option, toggling a star, changing a filter.
    case selection
    /// Flipping a card, committing a swipe.
    case cardFlip
    /// Session or game completed.
    case celebration

    var sensoryFeedback: SensoryFeedback {
        switch self {
        case .success: .success
        case .failure: .error
        case .warning: .warning
        case .selection: .selection
        case .cardFlip: .impact(flexibility: .soft, intensity: 0.6)
        case .celebration: .impact(weight: .heavy, intensity: 1)
        }
    }
}

/// A value that changes every time feedback should fire, even for the same event twice in a row.
struct HapticTrigger: Equatable {
    private(set) var event: HapticEvent?
    private var counter = 0

    mutating func fire(_ event: HapticEvent) {
        self.event = event
        counter += 1
    }
}

extension View {
    /// Plays the trigger's haptic when it fires — only if the user enabled haptics in Settings.
    func hapticFeedback(_ trigger: HapticTrigger) -> some View {
        modifier(HapticFeedbackModifier(trigger: trigger))
    }

    /// Plays `event` whenever `value` changes.
    func hapticFeedback<Value: Equatable>(_ event: HapticEvent, trigger value: Value) -> some View {
        modifier(ValueHapticModifier(event: event, value: value))
    }
}

private struct HapticFeedbackModifier: ViewModifier {
    @AppStorage(AppSettings.Keys.isHapticsEnabled) private var isHapticsEnabled = AppSettings.Defaults.isHapticsEnabled
    let trigger: HapticTrigger

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: trigger) { _, newTrigger in
            guard isHapticsEnabled else { return nil }
            return newTrigger.event?.sensoryFeedback
        }
    }
}

private struct ValueHapticModifier<Value: Equatable>: ViewModifier {
    @AppStorage(AppSettings.Keys.isHapticsEnabled) private var isHapticsEnabled = AppSettings.Defaults.isHapticsEnabled
    let event: HapticEvent
    let value: Value

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: value) { _, _ in
            isHapticsEnabled ? event.sensoryFeedback : nil
        }
    }
}
