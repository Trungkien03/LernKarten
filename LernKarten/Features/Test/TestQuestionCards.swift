import SwiftUI

/// Frame shared by every question in the test sheet.
struct TestQuestionFrame<Content: View>: View {
    let questionNumber: Int
    let totalQuestionCount: Int
    let typeTitle: String
    /// `nil` before submission; afterwards shows a ✓ / ✗ badge.
    let isCorrect: Bool?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            HStack(spacing: Spacing.xSmall) {
                Text(typeTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: Spacing.xSmall)
                if let isCorrect {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(isCorrect ? .green : .red)
                        .transition(.scale.combined(with: .opacity))
                }
                Text("\(questionNumber) / \(totalQuestionCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            content()
        }
        .padding(Spacing.large)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))
    }
}

struct TestTrueFalseCard: View {
    let question: TrueFalseQuestion
    @Binding var selectedAnswer: Bool?
    let isSubmitted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(question.prompt).font(.title3.weight(.medium))
            Divider()
            Text(question.proposedAnswer).font(.body)
            HStack(spacing: Spacing.small) {
                ForEach([true, false], id: \.self) { answer in
                    ChoiceOptionButton(
                        text: answer ? String(localized: "test.answer.true", bundle: .appLanguage) : String(localized: "test.answer.false", bundle: .appLanguage),
                        shortcutNumber: nil,
                        displayState: displayState(for: answer)
                    ) {
                        selectedAnswer = answer
                    }
                    .hapticFeedback(.selection, trigger: selectedAnswer)
                    .disabled(isSubmitted)
                }
            }
            if isSubmitted, !question.isProposedAnswerCorrect {
                Text("test.answer.expected \(question.correctAnswer)")
                    .font(.callout)
                    .foregroundStyle(.green)
            }
        }
    }

    private func displayState(for answer: Bool) -> ChoiceOptionButton.DisplayState {
        if isSubmitted {
            if answer == question.isProposedAnswerCorrect { return .correct }
            return selectedAnswer == answer ? .incorrect : .dimmed
        }
        return selectedAnswer == answer ? .selected : .idle
    }
}

struct TestMultipleChoiceCard: View {
    let question: MultipleChoiceQuestion
    @Binding var selectedOptionIndex: Int?
    let isSubmitted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(question.prompt).font(.title3.weight(.medium))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: Spacing.small)], spacing: Spacing.small) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { optionIndex, optionText in
                    ChoiceOptionButton(
                        text: optionText,
                        shortcutNumber: nil,
                        displayState: displayState(forOptionAt: optionIndex)
                    ) {
                        selectedOptionIndex = optionIndex
                    }
                    .disabled(isSubmitted)
                }
            }
            .hapticFeedback(.selection, trigger: selectedOptionIndex)
        }
    }

    private func displayState(forOptionAt optionIndex: Int) -> ChoiceOptionButton.DisplayState {
        if isSubmitted {
            if optionIndex == question.correctOptionIndex { return .correct }
            return selectedOptionIndex == optionIndex ? .incorrect : .dimmed
        }
        return selectedOptionIndex == optionIndex ? .selected : .idle
    }
}

struct TestMatchingCard: View {
    let question: MatchingQuestion
    @Binding var selectedAnswers: [UUID: String]
    let isSubmitted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("test.matching.instruction")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ForEach(Array(question.pairs.enumerated()), id: \.element.id) { pairIndex, pair in
                if pairIndex > 0 { Divider() }
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.small) {
                            matchingPrompt(for: pair)
                            answerPicker(for: pair).frame(maxWidth: 320)
                        }
                        VStack(alignment: .leading, spacing: Spacing.xSmall) {
                            matchingPrompt(for: pair)
                            answerPicker(for: pair)
                        }
                    }
                    if isSubmitted {
                        resultLine(for: pair)
                    }
                }
            }
        }
        .hapticFeedback(.selection, trigger: selectedAnswers)
    }

    private func matchingPrompt(for pair: MatchingQuestion.Pair) -> some View {
        Text(pair.prompt)
            .font(.body.weight(.medium))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func answerPicker(for pair: MatchingQuestion.Pair) -> some View {
        Picker("test.matching.answer", selection: answerBinding(for: pair)) {
            Text("common.choose").tag(String?.none)
            ForEach(question.shuffledAnswers, id: \.self) { answer in
                Text(answer).tag(String?.some(answer))
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .disabled(isSubmitted)
    }

    @ViewBuilder
    private func resultLine(for pair: MatchingQuestion.Pair) -> some View {
        if selectedAnswers[pair.id] == pair.answer {
            Label("test.answer.correct", systemImage: "checkmark").font(.caption).foregroundStyle(.green)
        } else {
            Label("test.answer.expected \(pair.answer)", systemImage: "xmark").font(.caption).foregroundStyle(.red)
        }
    }

    private func answerBinding(for pair: MatchingQuestion.Pair) -> Binding<String?> {
        Binding(
            get: { selectedAnswers[pair.id] },
            set: { selectedAnswers[pair.id] = $0 }
        )
    }
}

struct TestWrittenCard: View {
    let question: WrittenQuestion
    @Binding var answerText: String
    let isSubmitted: Bool
    let isCorrect: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(question.prompt).font(.title3.weight(.medium))
            TextField("test.written.placeholder", text: $answerText)
                .textFieldStyle(.roundedBorder)
                .answerInputStyle()
                .disabled(isSubmitted)
            if isSubmitted, !isCorrect {
                Text("test.answer.expected \(question.expectedAnswer)")
                    .font(.callout)
                    .foregroundStyle(.green)
                    .textSelection(.enabled)
            }
        }
    }
}
