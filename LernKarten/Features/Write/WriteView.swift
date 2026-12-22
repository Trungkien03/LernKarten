import SwiftUI

struct WriteView: View {
    private static let autoAdvanceDelay: Duration = .milliseconds(800)

    @State private var session: WriteSession
    @State private var hapticTrigger = HapticTrigger()
    private let offersStarredOnly: Bool

    /// `session` comes from `makeSession(for:)`, created once when the screen opens.
    init(source: StudySource, session: WriteSession) {
        offersStarredOnly = source.offersStarredOnly
        _session = State(initialValue: session)
    }

    static func makeSession(for source: StudySource) -> WriteSession {
        let session = WriteSession(source: source)
        #if DEBUG
        if ScreenshotDemoData.isShowing(.write), let card = session.currentCard {
            session.answerText = session.direction.answer(for: card)
        }
        #endif
        return session
    }

    var body: some View {
        StudyModeContainer {
            Group {
                switch session.phase {
                case .answering, .showingFeedback:
                    if let currentCard = session.currentCard {
                        if let resumedCardNumber = session.resumedCardNumber {
                            ResumeNoticeBanner(
                                message: String(localized: "write.resume.message \(resumedCardNumber) \(session.roundCards.count)", bundle: .appLanguage),
                                onStartOver: { withMotionAwareAnimation { session.restart() } },
                                onDismiss: { withMotionAwareAnimation { session.dismissResumeNotice() } }
                            )
                        }
                        progressHeader
                        questionView(for: currentCard)
                            .id(currentCard.persistentModelID)
                            .transition(.questionAdvance)
                    }
                case .roundSummary:
                    summaryView
                        .transition(.opacity)
                }
            }
            .motionAwareAnimation(AppAnimation.standard, value: session.phase)
        }
        .toolbar { optionsMenu }
        .hapticFeedback(hapticTrigger)
        .speakCommand(speakableTerm.map { term in { SpeechService.shared.speak(SpeakableText(term, language: .german)) } })
        .onChange(of: session.feedback) { _, newFeedback in
            guard let newFeedback else { return }
            hapticTrigger.fire(newFeedback.hapticEvent)
            if newFeedback.isCorrect, let term = session.currentCard?.term {
                SpeechService.shared.speakCorrectAnswer(term: term)
            }
        }
        .onDisappear { SpeechService.shared.stop() }
        .onChange(of: session.phase) { _, newPhase in
            if newPhase == .roundSummary, !session.roundCards.isEmpty {
                hapticTrigger.fire(.celebration)
            }
        }
        .task(id: session.feedback) {
            guard session.feedback?.isCorrect == true else { return }
            try? await Task.sleep(for: Self.autoAdvanceDelay)
            guard !Task.isCancelled else { return }
            withMotionAwareAnimation { session.continueToNextCard() }
        }
    }

    /// The German term may be read aloud only when it is the prompt or the answer has been revealed.
    private var speakableTerm: String? {
        guard let currentCard = session.currentCard else { return nil }
        let isAnswerVisible = session.phase == .showingFeedback
        return session.direction.isPromptTerm || isAnswerVisible ? currentCard.term : nil
    }

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            HStack(spacing: Spacing.medium) {
                Label("\(session.correctCards.count)", systemImage: "checkmark")
                    .foregroundStyle(.green)
                Label("\(session.incorrectCards.count)", systemImage: "xmark")
                    .foregroundStyle(.red)
                Spacer(minLength: Spacing.xSmall)
                Text("\(session.currentIndex + 1) / \(session.roundCards.count)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
            .contentTransition(.numericText())
            StudyProgressBar(
                segments: [
                    .init(value: session.correctCards.count, color: .green),
                    .init(value: session.incorrectCards.count, color: .red),
                ],
                total: session.roundCards.count
            )
        }
        .motionAwareAnimation(AppAnimation.standard, value: session.answeredCount)
    }

    private func questionView(for card: Flashcard) -> some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            QuestionPromptCard(
                label: session.direction.promptLabel,
                prompt: session.direction.prompt(for: card),
                speakableText: session.direction.isPromptTerm ? card.term : nil
            )

            if session.phase == .answering {
                WrittenAnswerInput(
                    answerText: $session.answerText,
                    placeholder: session.direction.isPromptTerm ? String(localized: "study.answer.typeDefinition", bundle: .appLanguage) : String(localized: "study.answer.typeTerm", bundle: .appLanguage),
                    onSubmit: { withMotionAwareAnimation { session.submitAnswer() } },
                    onSkip: { withMotionAwareAnimation { session.skipCurrentCard() } }
                )
                .transition(.opacity)
            } else if let feedback = session.feedback {
                AnswerFeedbackView(
                    feedback: feedback,
                    onOverride: { withMotionAwareAnimation { session.overrideAsCorrect() } },
                    onContinue: { withMotionAwareAnimation { session.continueToNextCard() } }
                )
                .transition(.feedbackAppear)
            }
        }
    }

    private var summaryView: some View {
        StudyCompletionView(
            systemImage: session.incorrectCards.isEmpty ? "checkmark.seal.fill" : "pencil.and.list.clipboard",
            title: session.roundCards.isEmpty ? String(localized: "study.empty.noCards", bundle: .appLanguage) : String(localized: "write.finished.score \(session.scorePercent)", bundle: .appLanguage),
            message: session.roundCards.isEmpty
                ? String(localized: "study.empty.starredOnlyHint", bundle: .appLanguage)
                : String(localized: "write.finished.summary \(session.correctCards.count) \(session.incorrectCards.count) \(session.roundCards.count)", bundle: .appLanguage)
        ) {
            if !session.incorrectCards.isEmpty {
                Button("write.finished.retryWrong \(session.incorrectCards.count)") {
                    withMotionAwareAnimation { session.retryIncorrectCards() }
                }
                .buttonStyle(.borderedProminent)
            }
            Button("study.action.restart") { withMotionAwareAnimation { session.restart() } }
                .buttonStyle(.bordered)
        }
    }

    @ToolbarContentBuilder
    private var optionsMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Picker("study.options.direction", selection: $session.direction) {
                    ForEach(StudyDirection.allCases) { direction in
                        Text(direction.title).tag(direction)
                    }
                }
                Toggle("study.options.shuffle", systemImage: "shuffle", isOn: $session.isShuffled)
                if offersStarredOnly {
                    Toggle("study.options.starredOnly", systemImage: "star", isOn: $session.isStarredOnly)
                }
            } label: {
                Label("common.options", systemImage: "slider.horizontal.3")
            }
        }
    }
}
