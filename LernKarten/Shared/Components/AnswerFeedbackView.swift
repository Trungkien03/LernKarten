import SwiftUI

/// What the user sees after answering: correct / incorrect, the right answer and the example.
struct AnswerFeedback: Equatable {
    let isCorrect: Bool
    let correctAnswer: String
    let userAnswer: String?
    let exampleSentence: String?
    /// True when a typed answer was only a typo away — the user may override it.
    let canOverride: Bool

    var hapticEvent: HapticEvent {
        if isCorrect { return .success }
        return canOverride ? .warning : .failure
    }
}

struct AnswerFeedbackView: View {
    let feedback: AnswerFeedback
    let onOverride: (() -> Void)?
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label(headline, systemImage: iconName)
                .font(.headline)
                .foregroundStyle(tintColor)
                .symbolEffect(.bounce, value: feedback)

            if !feedback.isCorrect {
                if let userAnswer = feedback.userAnswer, !userAnswer.isEmpty {
                    answerRow(title: String(localized: "answerFeedback.yourAnswer", bundle: .appLanguage), text: userAnswer, color: .red)
                }
                answerRow(title: String(localized: "answer.correct", bundle: .appLanguage), text: feedback.correctAnswer, color: .green)
            }

            if let exampleSentence = feedback.exampleSentence {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xSmall) {
                    Text("card.exampleWithText \(exampleSentence)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .italic()
                        .fixedSize(horizontal: false, vertical: true)
                    SpeakButton(text: exampleSentence)
                }
            }

            if !feedback.isCorrect {
                HStack(spacing: Spacing.small) {
                    if let onOverride, feedback.canOverride {
                        Button("answerFeedback.overrideCorrect", action: onOverride)
                            .buttonStyle(.bordered)
                    }
                    Spacer(minLength: Spacing.xSmall)
                    Button("common.continue", action: onContinue)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
                .controlSize(.large)
                .padding(.top, Spacing.xxSmall)
            }
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tintColor.opacity(0.08), in: RoundedRectangle(cornerRadius: CornerRadius.large))
        .overlay(
            RoundedRectangle(cornerRadius: CornerRadius.large)
                .strokeBorder(tintColor.opacity(0.25), lineWidth: 1)
        )
    }

    private var tintColor: Color {
        if feedback.isCorrect { return .green }
        return feedback.canOverride ? .orange : .red
    }

    private var iconName: String {
        if feedback.isCorrect { return "checkmark.seal.fill" }
        return feedback.canOverride ? "exclamationmark.triangle.fill" : "xmark.octagon.fill"
    }

    private var headline: String {
        if feedback.isCorrect { return String(localized: "answerFeedback.correct", bundle: .appLanguage) }
        return feedback.canOverride ? String(localized: "answerFeedback.almostCorrect", bundle: .appLanguage) : String(localized: "answerFeedback.wrong", bundle: .appLanguage)
    }

    private func answerRow(title: String, text: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(text)
                .font(.body.weight(.medium))
                .foregroundStyle(color)
                .textSelection(.enabled)
        }
    }
}
