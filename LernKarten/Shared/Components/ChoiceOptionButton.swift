import SwiftUI

/// One answer option in a multiple-choice question.
struct ChoiceOptionButton: View {
    enum DisplayState: Equatable {
        case idle
        case correct
        case incorrect
        case dimmed
        case selected
    }

    let text: String
    let shortcutNumber: Int?
    let displayState: DisplayState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.small) {
                if let shortcutNumber {
                    Text("\(shortcutNumber)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.secondary.opacity(0.15)))
                }
                Text(text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                statusIcon
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(backgroundColor, in: RoundedRectangle(cornerRadius: CornerRadius.medium))
            .overlay(
                RoundedRectangle(cornerRadius: CornerRadius.medium)
                    .strokeBorder(borderColor, lineWidth: displayState == .idle ? 1 : 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: CornerRadius.medium))
            .opacity(displayState == .dimmed ? 0.45 : 1)
        }
        .buttonStyle(.pressable)
        .shake(times: displayState == .incorrect ? 1 : 0)
        .motionAwareAnimation(AppAnimation.quick, value: displayState)
        .modifier(NumberShortcut(number: shortcutNumber))
        .accessibilityAddTraits(displayState == .selected ? .isSelected : [])
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch displayState {
        case .correct:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("answer.correct")
        case .incorrect:
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.red)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("answer.accessibility.wrong")
        default:
            EmptyView()
        }
    }

    private var backgroundColor: Color {
        switch displayState {
        case .correct: .green.opacity(0.12)
        case .incorrect: .red.opacity(0.12)
        case .selected: .accentColor.opacity(0.12)
        case .idle, .dimmed: .cardBackground
        }
    }

    private var borderColor: Color {
        switch displayState {
        case .correct: .green
        case .incorrect: .red
        case .selected: .accentColor
        case .idle, .dimmed: .secondary.opacity(0.25)
        }
    }
}

/// Binds the number keys 1–9 to answer options (handy on Mac and iPad keyboards).
private struct NumberShortcut: ViewModifier {
    let number: Int?

    func body(content: Content) -> some View {
        if let number, (1...9).contains(number), let character = String(number).first {
            content.keyboardShortcut(KeyEquivalent(character), modifiers: [])
        } else {
            content
        }
    }
}
