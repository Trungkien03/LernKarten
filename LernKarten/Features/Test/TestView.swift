import SwiftUI

/// Test mode: configure → answer the whole sheet → submit → review results.
struct TestView: View {
    private let source: StudySource

    @State private var configuration: TestConfiguration
    @State private var session: TestSession?
    @State private var isShowingResumeNotice: Bool
    @State private var isShowingUnansweredAlert = false
    @State private var hapticTrigger = HapticTrigger()

    /// Opens an unfinished test of this source where it was left; otherwise shows the setup
    /// with the defaults from Settings.
    init(source: StudySource) {
        self.source = source
        let resumedSession = TestSession.resumed(cards: source.cards, resumeKey: source.resumeKey)
        _configuration = State(initialValue: resumedSession?.configuration ?? StudyModeSettings.testConfiguration)
        _session = State(initialValue: resumedSession)
        _isShowingResumeNotice = State(initialValue: resumedSession != nil)
    }

    var body: some View {
        Group {
            if let session {
                testSheet(for: session)
            } else {
                TestSetupView(
                    availableCardCount: source.cards.count,
                    starredCardCount: source.offersStarredOnly ? source.cards.filter(\.isStarred).count : nil,
                    configuration: $configuration,
                    onStart: startNewTest
                )
            }
        }
        .background(Color.screenBackground)
        .motionAwareAnimation(AppAnimation.standard, value: session == nil)
        .hapticFeedback(hapticTrigger)
        #if DEBUG
        .task {
            guard ScreenshotDemoData.isShowing(.testResult), session == nil else { return }
            configuration.questionCount = 10
            let demoSession = TestSession(cards: source.cards, configuration: configuration)
            demoSession.fillDemoAnswers()
            demoSession.submit()
            session = demoSession
        }
        #endif
        .toolbar {
            if session != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button("Bài mới", systemImage: "arrow.counterclockwise") { abandonTest() }
                }
            }
        }
    }

    private func testSheet(for session: TestSession) -> some View {
        ScrollViewReader { scrollProxy in
            StudyModeContainer {
                if isShowingResumeNotice, !session.isSubmitted {
                    ResumeNoticeBanner(
                        message: String(localized: "Đang tiếp tục bài kiểm tra dở · đã trả lời \(session.answeredQuestionCount)/\(session.totalQuestionCount) câu", bundle: .appLanguage),
                        onStartOver: { abandonTest() },
                        onDismiss: { withMotionAwareAnimation { isShowingResumeNotice = false } }
                    )
                }
                if let result = session.result {
                    TestResultHeader(result: result) {
                        startNewTest()
                    } onChangeSettings: {
                        abandonTest()
                    }
                    .id(Self.topAnchorID)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                ForEach(session.items) { item in
                    questionCard(for: item, in: session)
                }

                if !session.isSubmitted {
                    Button {
                        if session.answeredQuestionCount < session.totalQuestionCount {
                            isShowingUnansweredAlert = true
                        } else {
                            submit(session, scrollProxy: scrollProxy)
                        }
                    } label: {
                        Text("Nộp bài (\(session.answeredQuestionCount)/\(session.totalQuestionCount))")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            .alert("Còn câu chưa trả lời", isPresented: $isShowingUnansweredAlert) {
                Button("Tiếp tục làm", role: .cancel) {}
                Button("Nộp bài") { submit(session, scrollProxy: scrollProxy) }
            } message: {
                Text("Bạn mới trả lời \(session.answeredQuestionCount)/\(session.totalQuestionCount) câu.")
            }
        }
    }

    @ViewBuilder
    private func questionCard(for item: TestItem, in session: TestSession) -> some View {
        @Bindable var session = session
        let questionNumber = session.firstQuestionNumber(of: item)
        let totalQuestionCount = session.totalQuestionCount

        switch item {
        case .trueFalse(let question):
            TestQuestionFrame(
                questionNumber: questionNumber,
                totalQuestionCount: totalQuestionCount,
                typeTitle: TestQuestionType.trueFalse.title,
                isCorrect: session.isSubmitted ? session.isCorrect(question) : nil
            ) {
                TestTrueFalseCard(
                    question: question,
                    selectedAnswer: $session.trueFalseAnswers[question.id],
                    isSubmitted: session.isSubmitted
                )
            }
        case .multipleChoice(let question):
            TestQuestionFrame(
                questionNumber: questionNumber,
                totalQuestionCount: totalQuestionCount,
                typeTitle: TestQuestionType.multipleChoice.title,
                isCorrect: session.isSubmitted ? session.isCorrect(question) : nil
            ) {
                TestMultipleChoiceCard(
                    question: question,
                    selectedOptionIndex: $session.multipleChoiceAnswers[question.id],
                    isSubmitted: session.isSubmitted
                )
            }
        case .matching(let question):
            TestQuestionFrame(
                questionNumber: questionNumber,
                totalQuestionCount: totalQuestionCount,
                typeTitle: String(localized: "\(TestQuestionType.matching.title) · câu \(questionNumber)–\(questionNumber + question.pairs.count - 1)", bundle: .appLanguage),
                isCorrect: session.isSubmitted ? question.pairs.allSatisfy(session.isCorrect) : nil
            ) {
                TestMatchingCard(
                    question: question,
                    selectedAnswers: $session.matchingAnswers,
                    isSubmitted: session.isSubmitted
                )
            }
        case .written(let question):
            TestQuestionFrame(
                questionNumber: questionNumber,
                totalQuestionCount: totalQuestionCount,
                typeTitle: TestQuestionType.written.title,
                isCorrect: session.isSubmitted ? session.isCorrect(question) : nil
            ) {
                TestWrittenCard(
                    question: question,
                    answerText: Binding(
                        get: { session.writtenAnswers[question.id] ?? "" },
                        set: { session.writtenAnswers[question.id] = $0 }
                    ),
                    isSubmitted: session.isSubmitted,
                    isCorrect: session.isCorrect(question)
                )
            }
        }
    }

    private static let topAnchorID = "testResultTop"

    private func startNewTest() {
        withMotionAwareAnimation {
            isShowingResumeNotice = false
            session = TestSession(cards: source.cards, configuration: configuration, resumeKey: source.resumeKey)
        }
        hapticTrigger.fire(.selection)
    }

    /// Leaves the current test (finished or not) and returns to the setup.
    private func abandonTest() {
        TestSession.discardSavedTest(resumeKey: source.resumeKey)
        withMotionAwareAnimation {
            isShowingResumeNotice = false
            session = nil
        }
    }

    private func submit(_ session: TestSession, scrollProxy: ScrollViewProxy) {
        withMotionAwareAnimation { session.submit() }
        let scorePercent = session.result?.percent ?? 0
        hapticTrigger.fire(scorePercent >= 80 ? .celebration : (scorePercent >= 50 ? .success : .warning))
        for card in session.items.flatMap(cards(in:)) {
            card.lastStudiedAt = .now
        }
        withMotionAwareAnimation {
            scrollProxy.scrollTo(Self.topAnchorID, anchor: .top)
        }
    }

    private func cards(in item: TestItem) -> [Flashcard] {
        switch item {
        case .trueFalse(let question): [question.card]
        case .multipleChoice(let question): [question.card]
        case .matching(let question): question.pairs.map(\.card)
        case .written(let question): [question.card]
        }
    }
}
