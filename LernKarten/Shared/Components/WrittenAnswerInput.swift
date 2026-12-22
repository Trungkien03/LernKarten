import SwiftUI

/// Text field + submit / "don't know" buttons for typed answers.
struct WrittenAnswerInput: View {
    @Binding var answerText: String
    let placeholder: String
    let onSubmit: () -> Void
    let onSkip: () -> Void

    @FocusState private var isFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            TextField(placeholder, text: $answerText)
                .textFieldStyle(.plain)
                .font(.title3)
                .padding(.horizontal, Spacing.medium)
                .frame(minHeight: 52)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.medium))
                .overlay(
                    RoundedRectangle(cornerRadius: CornerRadius.medium)
                        .strokeBorder(
                            isFieldFocused ? Color.accentColor : Color.secondary.opacity(0.25),
                            lineWidth: isFieldFocused ? 2 : 1
                        )
                )
                .motionAwareAnimation(AppAnimation.quick, value: isFieldFocused)
                .answerInputStyle()
                .submitLabel(.done)
                .focused($isFieldFocused)
                .onSubmit(onSubmit)

            HStack(spacing: Spacing.small) {
                Button("answer.dontKnow", action: onSkip)
                    .buttonStyle(.borderless)
                    .frame(minHeight: HitTarget.minimum)
                Spacer(minLength: Spacing.xSmall)
                Button("answer.submit", action: onSubmit)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(answerText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear { isFieldFocused = true }
    }
}
