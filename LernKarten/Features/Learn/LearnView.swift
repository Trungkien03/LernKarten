import SwiftUI

struct LearnView: View {
    private static let autoAdvanceDelay: Duration = .seconds(1)

    @State private var session: LearnSession
    @State private var isShowingOptions = false
    @State private var hapticTrigger = HapticTrigger()
    private let source: StudySource

    /// `session` comes from `makeSession(for:)`, created once when the screen opens.
    init(source: StudySource, session: LearnSession) {
        self.source = source
        _session = State(initialValue: session)
    }

    static func makeSession(for source: StudySource) -> LearnSession {
        let session = LearnSession(source: source)
        #if DEBUG
        if ScreenshotDemoData.isShowing(.learn) {
            var multipleChoiceOnly = session.options
            multipleChoiceOnly.isWrittenEnabled = false
            session.update(options: multipleChoiceOnly)
        }
        #endif
        return session
    }

    var body: some View {
        StudyModeContainer {
            if let resumedRoundNumber = session.resumedRoundNumber {
                ResumeNoticeBanner(
                    message: String(localized: "Đang tiếp tục vòng \(resumedRoundNumber) từ lần trước", bundle: .appLanguage),
                    onStartOver: { withMotionAwareAnimation { session.restart() } },
                    onDismiss: { withMotionAwareAnimation { session.dismissResumeNotice() } }
                )
            }
            progressHeader

            Group {
                switch session.phase {
                case .answering, .showingFeedback:
                    if let question = session.currentQuestion {
                        questionView(for: question)
                            .id(question.id)
                            .transition(.questionAdvance)
                    }
                case .roundSummary:
                    roundSummaryView
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                case .completed:
                    completedView
                        .transition(.opacity)
                }
            }
            .motionAwareAnimation(AppAnimation.standard, value: session.phase)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Tùy chọn", systemImage: "slider.horizontal.3") { isShowingOptions = true }
            }
        }
        .sheet(isPresented: $isShowingOptions) {
            LearnOptionsSheet(
                options: session.options,
                offersStarredOnly: source.offersStarredOnly,
                onApply: { newOptions in session.update(options: newOptions) },
                onResetProgress: { session.resetProgressAndRestart() }
            )
        }
        .hapticFeedback(hapticTrigger)
        .speakCommand(speakableTerm.map { term in { SpeechService.shared.speak(SpeakableText(term, language: .german)) } })
        .onChange(of: session.feedback) { _, newFeedback in
            guard let newFeedback else { return }
            hapticTrigger.fire(newFeedback.hapticEvent)
            if newFeedback.isCorrect, let term = session.currentQuestion?.card.term {
                SpeechService.shared.speakCorrectAnswer(term: term)
            }
        }
        .onDisappear { SpeechService.shared.stop() }
        .onChange(of: session.phase) { _, newPhase in
            if newPhase == .roundSummary || newPhase == .completed {
                hapticTrigger.fire(.celebration)
            }
        }
        .task(id: session.feedback) {
            guard session.feedback?.isCorrect == true else { return }
            try? await Task.sleep(for: Self.autoAdvanceDelay)
            guard !Task.isCancelled else { return }
            withMotionAwareAnimation { session.continueAfterFeedback() }
        }
    }

    /// The German term may be read aloud only when it is the prompt or the answer has been revealed.
    private var speakableTerm: String? {
        guard let question = session.currentQuestion else { return nil }
        let isAnswerVisible = session.phase == .showingFeedback
        return session.options.direction.isPromptTerm || isAnswerVisible ? question.card.term : nil
    }

    // MARK: - Subviews

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            HStack(spacing: Spacing.xSmall) {
                Text("Vòng \(session.roundNumber)")
                    .font(.subheadline.weight(.semibold))
                    .contentTransition(.numericText())
                Spacer(minLength: Spacing.xSmall)
                Text("Đã thuộc \(session.masteredCount) / \(session.totalCount)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            StudyProgressBar(
                segments: [
                    .init(value: session.masteredCount, color: .green),
                    .init(value: session.learningCount, color: .orange),
                ],
                total: session.totalCount
            )
        }
        .motionAwareAnimation(AppAnimation.standard, value: session.masteredCount)
    }

    private func questionView(for question: LearnQuestion) -> some View {
        let direction = session.options.direction
        return VStack(alignment: .leading, spacing: Spacing.large) {
            QuestionPromptCard(
                label: direction.promptLabel,
                prompt: direction.prompt(for: question.card),
                speakableText: direction.isPromptTerm ? question.card.term : nil
            )

            switch question {
            case .multipleChoice(let multipleChoiceQuestion):
                multipleChoiceOptions(for: multipleChoiceQuestion)
            case .written:
                if session.phase == .answering {
                    WrittenAnswerInput(
                        answerText: $session.writtenAnswer,
                        placeholder: direction.isPromptTerm ? String(localized: "Gõ định nghĩa", bundle: .appLanguage) : String(localized: "Gõ thuật ngữ tiếng Đức", bundle: .appLanguage),
                        onSubmit: { withMotionAwareAnimation { session.submitWrittenAnswer() } },
                        onSkip: { withMotionAwareAnimation { session.skipWrittenQuestion() } }
                    )
                    .transition(.opacity)
                }
            }

            if session.phase == .showingFeedback, let feedback = session.feedback {
                AnswerFeedbackView(
                    feedback: feedback,
                    onOverride: { withMotionAwareAnimation { session.overrideLastAnswerAsCorrect() } },
                    onContinue: { withMotionAwareAnimation { session.continueAfterFeedback() } }
                )
                .transition(.feedbackAppear)
            }
        }
    }

    private func multipleChoiceOptions(for question: MultipleChoiceQuestion) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Chọn đáp án đúng")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: Spacing.small)], spacing: Spacing.small) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { optionIndex, optionText in
                    ChoiceOptionButton(
                        text: optionText,
                        shortcutNumber: optionIndex + 1,
                        displayState: displayState(forOptionAt: optionIndex, in: question)
                    ) {
                        withMotionAwareAnimation { session.selectOption(at: optionIndex) }
                    }
                }
            }
        }
    }

    private func displayState(forOptionAt optionIndex: Int, in question: MultipleChoiceQuestion) -> ChoiceOptionButton.DisplayState {
        guard session.phase == .showingFeedback else { return .idle }
        if optionIndex == question.correctOptionIndex { return .correct }
        if optionIndex == session.selectedOptionIndex { return .incorrect }
        return .dimmed
    }

    private var roundSummaryView: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Label("Hoàn thành vòng \(session.roundNumber)!", systemImage: "flag.checkered")
                    .font(.title2.bold())
                Text("Thẻ chỉ được tính là đã thuộc khi bạn trả lời đúng ở dạng tự luận.")
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(session.roundCards.enumerated()), id: \.element.persistentModelID) { cardIndex, card in
                    if cardIndex > 0 { Divider() }
                    HStack(spacing: Spacing.small) {
                        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                            Text(card.term).fontWeight(.medium)
                            Text(card.meaning).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: Spacing.xSmall)
                        Text(card.learnStage.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(card.learnStage.tintColor)
                    }
                    .padding(.vertical, Spacing.small)
                }
            }
            .padding(.horizontal, Spacing.medium)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: CornerRadius.large))

            Button {
                withMotionAwareAnimation { session.startNextRound() }
            } label: {
                Text("Tiếp tục vòng \(session.roundNumber + 1)").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var completedView: some View {
        StudyCompletionView(
            systemImage: "trophy.fill",
            title: session.totalCount == 0 ? String(localized: "Không có thẻ để học", bundle: .appLanguage) : String(localized: "Bạn đã thuộc tất cả!", bundle: .appLanguage),
            message: session.totalCount == 0
                ? String(localized: "Hãy thêm thẻ hoặc tắt chế độ chỉ học thẻ gắn sao.", bundle: .appLanguage)
                : String(localized: "Đã thuộc \(session.totalCount) thẻ. Tuyệt vời!", bundle: .appLanguage)
        ) {
            if session.totalCount > 0 {
                Button("Học lại từ đầu") { withMotionAwareAnimation { session.resetProgressAndRestart() } }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
